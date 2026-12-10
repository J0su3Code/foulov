//! Récupérer notre historique depuis le téléphone de l'autre (nouveau téléphone sans phrase de récupération).
//!
//! 1. Le nouveau téléphone demande (`request_history`) : message chiffré par la session Signal.
//! 2. L'autre téléphone l'affiche ; s'il accepte (`offer_history`), il emballe son historique (messages, clés des
//!    photos et vidéos, dates, albums, lettres), **vu depuis l'autre côté** (« moi » et « toi » inversés), le chiffre avec
//!    une clé aléatoire (STREAM AES-256-GCM, comme les photos) et le dépose sur R2. La clé et l'empreinte partent dans un
//!    message chiffré (`HistoryOffer`).
//! 3. Le nouveau téléphone télécharge, vérifie l'empreinte SHA-256, importe (`import_history`), et retire l'archive
//!    de R2. Les photos et vidéos se retéléchargent ensuite, comme après une restauration.
//!
//! Seule une demande émise par ce téléphone est acceptée en retour (identifiant aléatoire) ; l'app ne propose
//! d'accepter que si la clé de l'autre est vérifiée.

use std::path::Path;

use prost::Message as _;
use rusqlite::{OptionalExtension, params};

use crate::backup::{RestoreSummary, bpb};
use crate::chat::{Outgoing, R, Received, db, hex, id_from_wire, kv_get, kv_set, now_ms, pb, random16, unhex};
use crate::chat_media::{FOR_TRANSFER, KIND_ARCHIVE, NewMedia, PendingUpload, drop_file, file_ref, insert_remote, valid_file};
use crate::device::{Device, DeviceError};

fn del(c: &rusqlite::Connection, k: &str) -> R<()> {
    c.execute("DELETE FROM kv WHERE k = ?1", params![k]).map_err(db)?;
    Ok(())
}

pub(crate) fn apply_request(c: &rusqlite::Connection, x: pb::Ref) -> R<Received> {
    let id = id_from_wire(&x.id).ok_or(DeviceError::BadMessage)?;
    kv_set(c, "history_asked", Some(&id), now_ms() as u64)?;
    Ok(Received::HistoryRequested)
}

/// Réponse « non » à notre demande : seulement pour la demande en cours de ce téléphone.
pub(crate) fn apply_declined(c: &rusqlite::Connection, x: pb::Ref) -> R<Received> {
    let req = id_from_wire(&x.id).ok_or(DeviceError::BadMessage)?;
    if kv_get(c, "history_wanted")?.as_deref() != Some(req.as_str()) {
        return Ok(Received::Nothing);
    }
    del(c, "history_wanted")?;
    kv_set(c, "history_declined", Some("1"), now_ms() as u64)?;
    Ok(Received::HistoryDeclined)
}

pub(crate) fn apply_offer(c: &rusqlite::Connection, x: pb::HistoryOffer) -> R<Received> {
    let req = id_from_wire(&x.request).ok_or(DeviceError::BadMessage)?;
    // Seulement en réponse à une demande de ce téléphone.
    if kv_get(c, "history_wanted")?.as_deref() != Some(req.as_str()) {
        return Ok(Received::Nothing);
    }
    let Some(f) = x.file.filter(|f| valid_file(f, &[KIND_ARCHIVE])) else { return Err(DeviceError::BadMessage) };
    let id = hex(&random16());
    insert_remote(c, &id, &f, FOR_TRANSFER)?;
    kv_set(c, "history_incoming", Some(&id), now_ms() as u64)?;
    del(c, "history_wanted")?;
    Ok(Received::HistoryOffered)
}

/// L'historique vu depuis l'autre téléphone : « moi » devient « toi », réactions échangées.
fn mirror(mut b: bpb::Backup) -> bpb::Backup {
    for m in &mut b.messages {
        m.from_me = !m.from_me;
        std::mem::swap(&mut m.my_reaction, &mut m.their_reaction);
        // Devenu « mien » : distribué, ou lu s'il l'avait lu. Devenu « sien » : lu (il était chez moi).
        m.status = if m.from_me { m.status.clamp(2, 3) } else { 3 };
    }
    for l in &mut b.letters {
        l.from_me = !l.from_me;
        l.starred = false;
    }
    // Les photos de notre profil et les petites valeurs reviennent par le renvoi de notre espace (`resync`).
    b.media.retain(|m| m.purpose == 0);
    b.pictures.clear();
    b.kv.clear();
    b
}

/// État du transfert vu par ce téléphone.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct HistoryState {
    /// Son nouveau téléphone demande notre historique.
    pub asked: bool,
    /// Ce téléphone a demandé l'historique et attend.
    pub waiting: bool,
    /// L'historique est arrivé : téléchargement en cours (`ready` faux) ou prêt à importer.
    pub incoming: bool,
    pub ready: bool,
    /// Depuis quand ce téléphone attend (ms), si `waiting`.
    pub waiting_since: Option<u64>,
    /// L'autre a refusé la dernière demande (jusqu'à ce que l'écran l'ait montré).
    pub declined: bool,
}

impl Device {
    pub fn history_state(&self) -> R<HistoryState> {
        let c = self.store.conn.lock();
        let incoming = kv_get(&c, "history_incoming")?;
        let ready = match &incoming {
            Some(id) => c
                .query_row("SELECT state FROM media WHERE message_id = ?1", params![id], |r| r.get::<_, i64>(0))
                .optional()
                .map_err(db)?
                == Some(1),
            None => false,
        };
        let waiting_since: Option<i64> = c
            .query_row("SELECT at FROM kv WHERE k = 'history_wanted' AND v IS NOT NULL", [], |r| r.get(0))
            .optional()
            .map_err(db)?;
        Ok(HistoryState {
            asked: kv_get(&c, "history_asked")?.is_some(),
            waiting: waiting_since.is_some(),
            incoming: incoming.is_some(),
            ready,
            waiting_since: waiting_since.map(|t| t as u64),
            declined: kv_get(&c, "history_declined")?.is_some(),
        })
    }

    /// Nouveau téléphone : demande notre historique à l'autre.
    pub fn request_history(&mut self, partner: &str) -> R<Outgoing> {
        let id = random16();
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            del(&self.store.conn.lock(), "history_declined")?;
            kv_set(&self.store.conn.lock(), "history_wanted", Some(&hex(&id)), now_ms() as u64)?;
            self.enqueue(partner, pb::Body::HistoryRequest(pb::Ref { id: id.to_vec() }), None)
        })
    }

    /// Refuser la demande : elle est oubliée ici, et un « non » chiffré prévient l'autre téléphone, qui cesse
    /// d'attendre. `None` s'il n'y avait pas de demande.
    pub fn decline_history(&mut self, partner: &str) -> R<Option<Outgoing>> {
        let Some(req) = kv_get(&self.store.conn.lock(), "history_asked")? else { return Ok(None) };
        let Some(id) = unhex(&req) else {
            del(&self.store.conn.lock(), "history_asked")?;
            return Ok(None);
        };
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            del(&self.store.conn.lock(), "history_asked")?;
            self.enqueue(partner, pb::Body::HistoryDeclined(pb::Ref { id }), None).map(Some)
        })
    }

    /// Ce téléphone renonce à sa demande (ou referme le « non » reçu) : plus rien n'attend.
    pub fn cancel_history_request(&self) -> R<()> {
        let c = self.store.conn.lock();
        del(&c, "history_wanted")?;
        del(&c, "history_declined")
    }

    /// Accepter : prépare l'archive chiffrée dans `dir` ; elle partira une fois déposée sur R2 (`media_uploaded`).
    pub fn offer_history(&mut self, partner: &str, dir: &Path) -> R<PendingUpload> {
        // L'historique ne part que vers une clé vérifiée (lien, QR code ou invitation), contrôlé ici, dans le cœur.
        if !self.is_verified(partner)? {
            return Err(DeviceError::Protocol("clé du partenaire non vérifiée".into()));
        }
        let req = kv_get(&self.store.conn.lock(), "history_asked")?.ok_or_else(|| DeviceError::Protocol("aucune demande".into()))?;
        let plain = mirror(self.snapshot()?).encode_to_vec();
        let id = hex(&random16());
        let m = NewMedia { kind: KIND_ARCHIVE, mime: "application/octet-stream", width: 0, height: 0, duration_ms: 0, thumb: &[], caption: "", reply_to: None };
        let up = self.create_file(dir, &id, Some(&plain), None, &m, FOR_TRANSFER)?;
        let c = self.store.conn.lock();
        kv_set(&c, "history_offer", Some(&format!("{id}|{req}")), now_ms() as u64)?;
        del(&c, "history_asked")?;
        Ok(up)
    }

    pub(crate) fn history_uploaded(&mut self, partner: &str, id: &str, object_key: &str) -> R<Option<Outgoing>> {
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            let body = {
                let c = self.store.conn.lock();
                c.execute("UPDATE media SET object_key = ?2, state = 1 WHERE message_id = ?1 AND state = 0", params![id, object_key])
                    .map_err(db)?;
                let offer = kv_get(&c, "history_offer")?;
                let Some((mid, req)) = offer.as_deref().and_then(|o| o.split_once('|')) else {
                    drop_file(&c, id, true)?;
                    return Ok(None);
                };
                if mid != id {
                    drop_file(&c, id, true)?;
                    return Ok(None);
                }
                let f = file_ref(&c, id)?;
                let req = unhex(req).ok_or(DeviceError::BadMessage)?;
                // Le chiffré local ne sert plus ; l'objet R2 reste, l'autre téléphone le retirera après l'import.
                drop_file(&c, id, false)?;
                del(&c, "history_offer")?;
                pb::HistoryOffer { request: req, file: f }
            };
            self.enqueue(partner, pb::Body::HistoryOffer(body), None).map(Some)
        })
    }

    /// L'archive est téléchargée et vérifiée : on l'importe, puis on la retire (ici et de R2).
    /// `None` : rien à importer (pas encore téléchargée, ou aucun transfert).
    pub fn import_history(&mut self) -> R<Option<RestoreSummary>> {
        let st = self.history_state()?;
        if !st.ready {
            return Ok(None);
        }
        let id = kv_get(&self.store.conn.lock(), "history_incoming")?.unwrap_or_default();
        let result = self.open_media(&id).and_then(|plain| {
            let mut b = bpb::Backup::decode(plain.as_slice()).map_err(|_| DeviceError::BadMessage)?;
            drop(plain);
            // L'archive vient du partenaire : on n'en garde que l'historique. Réglages, photos du profil et
            // fichiers techniques reviennent par le renvoi de l'espace, chacun validé comme un message normal.
            b.kv.clear();
            b.pictures.clear();
            b.media.retain(|m| m.purpose == 0);
            self.import_snapshot(&b)
        });
        // Réussi ou non, l'archive est oubliée : une archive illisible ne doit pas être retentée à chaque ouverture.
        let c = self.store.conn.lock();
        drop_file(&c, &id, true)?;
        del(&c, "history_incoming")?;
        Ok(Some(result?))
    }
}
