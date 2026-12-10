//! Messagerie du couple (`docs/SECURITY.md` §4bis).
//!
//! - Chaque contenu (texte, accusé de réception, réaction) est encodé en protobuf, préfixé d'un octet de
//!   version, puis complété jusqu'au multiple de 160 octets suivant (remplissage de Signal : 0x80 puis des
//!   zéros). Le serveur ne voit donc qu'une taille arrondie, puis le tout est chiffré par la session Signal.
//! - Déchiffrer et enregistrer se font dans **une seule transaction** : si l'app s'arrête au milieu, ni le
//!   ratchet ni l'historique n'avancent, et l'enveloppe sera simplement retraitée.
//! - Envoyer : le message et son enveloppe chiffrée sont enregistrés ensemble dans la boîte d'envoi. En cas
//!   d'échec réseau, on renvoie exactement la même enveloppe (même identifiant) : le serveur ignore le doublon.
//! - Une enveloppe déjà traitée n'est jamais appliquée deux fois (table `seen_envelopes`).

use std::time::{SystemTime, UNIX_EPOCH};

use prost::Message as _;
use rand::TryRngCore as _;
use rand::rngs::OsRng;
use rusqlite::{OptionalExtension, params};

use crate::device::{Device, DeviceError, Envelope};
use crate::store::StoreError;

/// Version du format des contenus, en tête du texte clair.
const FORMAT_V1: u8 = 1;
/// Taille des blocs de remplissage (la même que Signal).
const PAD_BLOCK: usize = 160;
/// Longueur maximale d'un message texte, en octets UTF-8.
pub const MAX_TEXT_BYTES: usize = 16 * 1024;
/// Contenus d'une version plus récente gardés pour après la mise à jour : au plus ce nombre.
const MAX_UNKNOWN_CONTENTS: i64 = 2000;
/// Un message peut être modifié pendant 15 minutes après son envoi (comme WhatsApp).
pub const EDIT_WINDOW_MS: i64 = 15 * 60_000;
/// Marge pour les horloges un peu décalées entre les deux téléphones.
const EDIT_GRACE_MS: i64 = 2 * 60_000;
/// Une modification arrive peu après le message (elle part juste derrière lui) : au-delà d'un jour après sa
/// réception ici, elle est refusée, même si l'heure annoncée par l'expéditeur semble dans le délai.
const EDIT_ARRIVAL_MS: i64 = 24 * 3_600_000;
/// Plaintext historique envoyé à l'appairage (`CoupleService._hello`) : reconnu et ignoré.
const LEGACY_HELLO: &[u8] = b"FOULOVE:BONJOUR:1";

pub mod pb {
    //! Schéma des contenus chiffrés. Ne jamais réutiliser un numéro de champ.

    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Content {
        #[prost(oneof = "Body", tags = "1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24")]
        pub body: Option<Body>,
    }

    #[derive(Clone, PartialEq, prost::Oneof)]
    pub enum Body {
        #[prost(message, tag = "1")]
        Text(Text),
        #[prost(message, tag = "2")]
        Receipt(Receipt),
        #[prost(message, tag = "3")]
        Reaction(Reaction),
        #[prost(message, tag = "4")]
        Profile(Profile),
        #[prost(message, tag = "5")]
        Couple(Couple),
        #[prost(message, tag = "6")]
        Media(Media),
        #[prost(message, tag = "7")]
        Delete(Delete),
        #[prost(message, tag = "8")]
        Date(DateEntry),
        #[prost(message, tag = "9")]
        Setting(Setting),
        #[prost(message, tag = "10")]
        Picture(Picture),
        #[prost(message, tag = "11")]
        Moment(Moment),
        #[prost(message, tag = "12")]
        MomentSeen(Ref),
        #[prost(message, tag = "13")]
        Album(Album),
        #[prost(message, tag = "14")]
        Letter(Letter),
        #[prost(message, tag = "15")]
        LetterRead(Ref),
        #[prost(message, tag = "16")]
        MomentGone(Ref),
        #[prost(message, tag = "17")]
        HistoryRequest(Ref),
        #[prost(message, tag = "18")]
        HistoryOffer(HistoryOffer),
        /// Un sticker (même description qu'une photo, `kind` = 4). Numéro à part : une version qui ne connaît pas
        /// les stickers le garde de côté et l'affichera après sa mise à jour, au lieu de le rejeter.
        #[prost(message, tag = "19")]
        Sticker(Media),
        /// Modification d'un de ses messages par son auteur, dans les minutes qui suivent l'envoi.
        #[prost(message, tag = "20")]
        Edit(Edit),
        /// Photo ou vidéo en **vue unique** (sans miniature). Numéro à part : une version qui ne la connaît pas la
        /// garde de côté au lieu de l'afficher comme une photo ordinaire.
        #[prost(message, tag = "21")]
        ViewOnce(Media),
        /// La vue unique a été ouverte (puis détruite) chez le destinataire.
        #[prost(message, tag = "22")]
        ViewOnceOpened(Ref),
        /// Photo ou vidéo ajoutée directement à un album (importée du téléphone, comme un album partagé) : elle va
        /// dans Souvenirs, pas dans la conversation. Numéro à part : une version qui ne la connaît pas la garde de
        /// côté au lieu de l'afficher dans la conversation.
        #[prost(message, tag = "23")]
        AlbumMedia(Media),
        /// L'autre téléphone a refusé notre demande d'historique (ou l'a ignorée) : on cesse d'attendre. Numéro à
        /// part : une version qui ne le connaît pas le garde de côté.
        #[prost(message, tag = "24")]
        HistoryDeclined(Ref),
    }

    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Edit {
        #[prost(bytes = "vec", tag = "1")]
        pub target: Vec<u8>,
        /// Nouveau texte (ou nouvelle légende d'une photo ou vidéo).
        #[prost(string, tag = "2")]
        pub body: String,
        #[prost(uint64, tag = "3")]
        pub edited_at: u64,
    }

    /// Réponse à une demande d'historique : le fichier chiffré déposé sur R2 et sa clé.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct HistoryOffer {
        /// Identifiant de la demande.
        #[prost(bytes = "vec", tag = "1")]
        pub request: Vec<u8>,
        #[prost(message, optional, tag = "2")]
        pub file: Option<FileRef>,
    }

    /// Une petite valeur de « Notre espace » (bio, histoire, style des bulles, anniversaire…).
    /// `personal` : elle décrit l'expéditeur (son anniversaire, la couleur de ses bulles), sinon le couple.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Setting {
        #[prost(string, tag = "1")]
        pub key: String,
        /// Absent = retirée.
        #[prost(string, optional, tag = "2")]
        pub value: Option<String>,
        #[prost(uint64, tag = "3")]
        pub updated_at: u64,
        #[prost(bool, tag = "4")]
        pub personal: bool,
    }

    /// Fichier chiffré sur R2 : sa clé, son empreinte et ses dimensions voyagent ici, dans le message chiffré.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct FileRef {
        #[prost(uint32, tag = "1")]
        pub kind: u32,
        #[prost(string, tag = "2")]
        pub object_key: String,
        #[prost(bytes = "vec", tag = "3")]
        pub file_key: Vec<u8>,
        #[prost(bytes = "vec", tag = "4")]
        pub sha256: Vec<u8>,
        #[prost(uint64, tag = "5")]
        pub size: u64,
        #[prost(string, tag = "6")]
        pub mime: String,
        #[prost(uint32, tag = "7")]
        pub width: u32,
        #[prost(uint32, tag = "8")]
        pub height: u32,
        #[prost(uint32, tag = "9")]
        pub duration_ms: u32,
        #[prost(bytes = "vec", tag = "10")]
        pub thumb: Vec<u8>,
    }

    /// Photo du couple, couverture ou fond de conversation. Sans fichier = retirée.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Picture {
        #[prost(string, tag = "1")]
        pub slot: String,
        #[prost(uint64, tag = "2")]
        pub updated_at: u64,
        #[prost(message, optional, tag = "3")]
        pub file: Option<FileRef>,
    }

    /// Un instant (story) : photo, vidéo ou texte, visible 24 h.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Moment {
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
        #[prost(uint64, tag = "2")]
        pub created_at: u64,
        /// 1 photo, 2 vidéo, 4 texte.
        #[prost(uint32, tag = "3")]
        pub kind: u32,
        #[prost(string, tag = "4")]
        pub text: String,
        /// Fond d'un instant texte (numéro de dégradé).
        #[prost(uint32, tag = "5")]
        pub style: u32,
        #[prost(message, optional, tag = "6")]
        pub file: Option<FileRef>,
    }

    /// Désigne un instant ou une lettre (vu, lue, retiré).
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Ref {
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
    }

    /// Un album, envoyé en entier à chaque modification ; le plus récent l'emporte.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Album {
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
        #[prost(string, tag = "2")]
        pub title: String,
        #[prost(uint64, tag = "3")]
        pub updated_at: u64,
        #[prost(bool, tag = "4")]
        pub deleted: bool,
        /// Identifiants des messages photo ou vidéo, dans l'ordre.
        #[prost(bytes = "vec", repeated, tag = "5")]
        pub items: Vec<Vec<u8>>,
    }

    /// Une lettre, ou une capsule si `open_at` est dans le futur.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Letter {
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
        #[prost(uint64, tag = "2")]
        pub sent_at: u64,
        #[prost(string, tag = "3")]
        pub title: String,
        #[prost(string, tag = "4")]
        pub body: String,
        #[prost(uint64, optional, tag = "5")]
        pub open_at: Option<u64>,
        /// Mise en forme (papier, écriture, encre…), « clé=valeur;… ». Vide : lettre simple. Une version qui ne la
        /// connaît pas ignore ce champ et montre la lettre sans mise en forme.
        #[prost(string, tag = "6")]
        pub style: String,
    }

    /// Une date importante du couple (ou sa suppression).
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct DateEntry {
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
        #[prost(string, tag = "2")]
        pub title: String,
        /// « AAAA-MM-JJ ».
        #[prost(string, tag = "3")]
        pub date: String,
        #[prost(bool, tag = "4")]
        pub yearly: bool,
        #[prost(uint32, optional, tag = "5")]
        pub remind_days: Option<u32>,
        #[prost(uint64, tag = "6")]
        pub updated_at: u64,
        #[prost(bool, tag = "7")]
        pub deleted: bool,
    }

    /// « Supprimer pour nous deux » : l'expéditeur retire un de ses propres messages.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Delete {
        #[prost(bytes = "vec", tag = "1")]
        pub target: Vec<u8>,
    }

    /// Photo ou vidéo. Le fichier, chiffré sur le téléphone, est sur R2 sous un nom aléatoire ; sa clé, son
    /// empreinte, ses dimensions et une miniature voyagent ici, dans le message chiffré.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Media {
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
        #[prost(uint64, tag = "2")]
        pub sent_at: u64,
        #[prost(string, tag = "3")]
        pub caption: String,
        #[prost(bytes = "vec", optional, tag = "4")]
        pub reply_to: Option<Vec<u8>>,
        /// 1 = photo, 2 = vidéo.
        #[prost(uint32, tag = "5")]
        pub kind: u32,
        #[prost(string, tag = "6")]
        pub object_key: String,
        #[prost(bytes = "vec", tag = "7")]
        pub file_key: Vec<u8>,
        /// SHA-256 du fichier chiffré.
        #[prost(bytes = "vec", tag = "8")]
        pub sha256: Vec<u8>,
        /// Taille du fichier chiffré.
        #[prost(uint64, tag = "9")]
        pub size: u64,
        #[prost(string, tag = "10")]
        pub mime: String,
        #[prost(uint32, tag = "11")]
        pub width: u32,
        #[prost(uint32, tag = "12")]
        pub height: u32,
        #[prost(uint32, tag = "13")]
        pub duration_ms: u32,
        /// Miniature JPEG, affichée aussitôt pendant le téléchargement.
        #[prost(bytes = "vec", tag = "14")]
        pub thumb: Vec<u8>,
    }

    /// Le prénom que l'expéditeur se donne (affiché chez le partenaire, sauf s'il lui a choisi un surnom).
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Profile {
        #[prost(string, tag = "1")]
        pub name: String,
        #[prost(uint64, tag = "2")]
        pub updated_at: u64,
    }

    /// Informations communes au couple. La modification la plus récente l'emporte, des deux côtés.
    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Couple {
        /// « AAAA-MM-JJ », vide si non renseignée.
        #[prost(string, tag = "1")]
        pub together_since: String,
        #[prost(uint64, tag = "2")]
        pub updated_at: u64,
    }

    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Text {
        /// Identifiant aléatoire de 16 octets choisi par l'expéditeur.
        #[prost(bytes = "vec", tag = "1")]
        pub id: Vec<u8>,
        /// Heure d'envoi selon l'expéditeur, en millisecondes.
        #[prost(uint64, tag = "2")]
        pub sent_at: u64,
        #[prost(string, tag = "3")]
        pub body: String,
        #[prost(bytes = "vec", optional, tag = "4")]
        pub reply_to: Option<Vec<u8>>,
        /// Réponse à un instant (son identifiant).
        #[prost(bytes = "vec", optional, tag = "5")]
        pub moment: Option<Vec<u8>>,
    }

    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Receipt {
        /// 2 = distribué, 3 = lu (mêmes valeurs que `status`).
        #[prost(uint32, tag = "1")]
        pub kind: u32,
        #[prost(bytes = "vec", repeated, tag = "2")]
        pub ids: Vec<Vec<u8>>,
    }

    #[derive(Clone, PartialEq, prost::Message)]
    pub struct Reaction {
        #[prost(bytes = "vec", tag = "1")]
        pub target: Vec<u8>,
        /// Vide = réaction retirée.
        #[prost(string, tag = "2")]
        pub emoji: String,
    }
}

pub const STATUS_PENDING: u8 = 0;
pub const STATUS_SENT: u8 = 1;
pub const STATUS_DELIVERED: u8 = 2;
pub const STATUS_READ: u8 = 3;

/// Photo ou vidéo jointe à un message.
#[derive(Clone, Debug, PartialEq)]
pub struct MediaInfo {
    /// 1 = photo, 2 = vidéo.
    pub kind: u8,
    pub mime: String,
    pub width: u32,
    pub height: u32,
    pub duration_ms: u32,
    pub thumb: Vec<u8>,
    /// 0 = à envoyer, 1 = sur ce téléphone, 2 = à télécharger, 3 = illisible (altéré), 4 = détruit (vue unique).
    pub state: u8,
    /// Vue unique : 0 non, 1 pas encore ouverte, 2 ouverte, 3 en cours d'affichage, 4 expirée.
    pub view_once: u8,
    /// Ajoutée directement à un album : visible dans Souvenirs, jamais dans la conversation.
    pub album_only: bool,
}

/// Un message de l'historique local.
#[derive(Clone, Debug, PartialEq)]
pub struct ChatMessage {
    /// 32 caractères hexadécimaux.
    pub id: String,
    pub from_me: bool,
    pub body: String,
    pub reply_to: Option<String>,
    pub sent_at: i64,
    pub status: u8,
    pub my_reaction: Option<String>,
    pub their_reaction: Option<String>,
    pub media: Option<MediaInfo>,
    /// Supprimé : il ne reste que la trace « Message supprimé » (ni texte, ni fichier, ni réaction).
    pub deleted: bool,
    /// Réponse à un instant : son texte et sa miniature, gardés même après ses 24 h.
    pub quote: Option<Quote>,
    /// Modifié par son auteur : heure de la dernière modification.
    pub edited_at: Option<i64>,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Quote {
    pub text: String,
    pub thumb: Vec<u8>,
}

/// Enveloppe chiffrée à déposer sur le serveur, avec son identifiant (format UUID, choisi ici).
#[derive(Clone, Debug)]
pub struct Outgoing {
    pub envelope_id: String,
    pub envelope: Envelope,
    /// Mérite une notification (message, réaction). Les accusés de réception ne réveillent pas le téléphone :
    /// le serveur apprend seulement « notifier ou non », comme avec l'indicateur `urgent` de Signal.
    pub urgent: bool,
}

/// Profil du couple, tel que vu par ce téléphone. Rien de tout cela n'est visible du serveur.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct CoupleProfile {
    pub my_name: Option<String>,
    /// Prénom envoyé par le partenaire.
    pub partner_name: Option<String>,
    /// Surnom donné au partenaire : reste sur ce téléphone, jamais envoyé.
    pub partner_nickname: Option<String>,
    /// « AAAA-MM-JJ ».
    pub together_since: Option<String>,
}

const MAX_NAME_CHARS: usize = 40;

pub(crate) fn clean_name(s: &str) -> Option<String> {
    let t: String = s.trim().chars().filter(|c| !c.is_control()).collect();
    (!t.is_empty() && t.chars().count() <= MAX_NAME_CHARS).then_some(t)
}

/// Date « AAAA-MM-JJ » plausible (de 1900 à aujourd'hui + 1 an), vérifiée sans dépendance.
pub(crate) fn valid_date(s: &str) -> bool {
    let b = s.as_bytes();
    if b.len() != 10 || b[4] != b'-' || b[7] != b'-' {
        return false;
    }
    let (Ok(y), Ok(m), Ok(d)) = (s[0..4].parse::<u32>(), s[5..7].parse::<u32>(), s[8..10].parse::<u32>()) else {
        return false;
    };
    let leap = (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;
    let days = [31, if leap { 29 } else { 28 }, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    (1900..=2200).contains(&y) && (1..=12).contains(&m) && d >= 1 && d <= days[(m - 1) as usize]
}

/// Ce que la réception d'une enveloppe a changé.
#[derive(Clone, Debug, PartialEq)]
pub enum Received {
    /// Nouveau message du partenaire (il faut lui renvoyer un accusé « distribué »).
    Message(ChatMessage),
    /// Messages dont le statut ou les réactions ont changé.
    Updated(Vec<String>),
    /// Le profil du couple a changé (prénom, date « ensemble depuis », bio, photos, style…).
    Profile,
    /// Les dates importantes ont changé.
    Dates,
    /// Les instants ont changé (nouveau, vu, retiré).
    Moments,
    /// Les lettres ont changé (nouvelle, lue).
    Letters,
    /// Les albums ont changé.
    Albums,
    /// Son nouveau téléphone demande notre historique (à accepter ou refuser).
    HistoryRequested,
    /// Notre historique arrive (à télécharger, puis à importer).
    HistoryOffered,
    /// L'autre a refusé d'envoyer notre historique.
    HistoryDeclined,
    /// Rien à afficher : doublon, message d'appairage, contenu d'une version future.
    Nothing,
    /// Enveloppe illisible (altérée ou corrompue) : écartée, jamais affichée.
    Rejected,
}

pub(crate) type R<T> = Result<T, DeviceError>;

pub(crate) fn db(e: rusqlite::Error) -> DeviceError {
    DeviceError::Store(StoreError::from(e))
}

pub(crate) fn now_ms() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_millis() as i64).unwrap_or(0)
}

pub(crate) fn random16() -> [u8; 16] {
    let mut b = [0u8; 16];
    OsRng.try_fill_bytes(&mut b).expect("générateur du système");
    b
}

pub(crate) fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

pub(crate) fn unhex(s: &str) -> Option<Vec<u8>> {
    if s.len() % 2 != 0 {
        return None;
    }
    (0..s.len()).step_by(2).map(|i| u8::from_str_radix(s.get(i..i + 2)?, 16).ok()).collect()
}

/// Identifiant de message reçu : exactement 16 octets.
pub(crate) fn id_from_wire(b: &[u8]) -> Option<String> {
    (b.len() == 16).then(|| hex(b))
}

/// UUID version 4 (format attendu par la colonne `envelopes.id`).
fn uuid_v4() -> String {
    let mut b = random16();
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    let h = hex(&b);
    format!("{}-{}-{}-{}-{}", &h[0..8], &h[8..12], &h[12..16], &h[16..20], &h[20..32])
}

/// Remplissage de Signal : 0x80 puis des zéros jusqu'au multiple de 160 octets suivant.
pub fn pad(mut plain: Vec<u8>) -> Vec<u8> {
    plain.push(0x80);
    let target = plain.len().div_ceil(PAD_BLOCK) * PAD_BLOCK;
    plain.resize(target, 0);
    plain
}

/// Retire le remplissage ; refuse tout ce qui n'en a pas la forme exacte.
pub fn unpad(padded: &[u8]) -> Option<&[u8]> {
    let end = padded.iter().rposition(|&b| b != 0)?;
    (padded[end] == 0x80).then(|| &padded[..end])
}

fn encode(body: pb::Body) -> Vec<u8> {
    let mut v = vec![FORMAT_V1];
    pb::Content { body: Some(body) }.encode(&mut v).expect("Vec extensible");
    pad(v)
}

pub(crate) fn row_to_message(r: &rusqlite::Row<'_>) -> rusqlite::Result<ChatMessage> {
    let kind: Option<i64> = r.get(8)?;
    let media = match kind {
        Some(k) => Some(MediaInfo {
            kind: k as u8,
            mime: r.get(9)?,
            width: r.get::<_, i64>(10)? as u32,
            height: r.get::<_, i64>(11)? as u32,
            duration_ms: r.get::<_, i64>(12)? as u32,
            thumb: r.get(13)?,
            state: r.get::<_, i64>(14)? as u8,
            view_once: r.get::<_, Option<i64>>(19)?.unwrap_or(0) as u8,
            album_only: r.get::<_, Option<i64>>(20)?.unwrap_or(0) == 1,
        }),
        None => None,
    };
    Ok(ChatMessage {
        id: r.get(0)?,
        from_me: r.get::<_, i64>(1)? == 1,
        body: r.get(2)?,
        reply_to: r.get(3)?,
        sent_at: r.get(4)?,
        status: r.get::<_, i64>(5)? as u8,
        my_reaction: r.get(6)?,
        their_reaction: r.get(7)?,
        media,
        deleted: r.get::<_, i64>(15)? == 1,
        quote: match r.get::<_, Option<String>>(16)? {
            Some(text) => Some(Quote { text, thumb: r.get::<_, Option<Vec<u8>>>(17)?.unwrap_or_default() }),
            None => None,
        },
        edited_at: r.get(18)?,
    })
}

/// Seuls les textes et les légendes de photos ou vidéos se modifient (pas les vocaux ni les stickers).
fn editable_kind(kind: Option<i64>) -> bool {
    matches!(kind, None | Some(1) | Some(2))
}

/// Efface le contenu d'un message (texte, réactions, photo ou vidéo et son fichier chiffré local) et ne garde que
/// la trace « supprimé ». `from_me` : n'agit que sur les messages de cet auteur (`None` : n'importe lequel).
pub(crate) fn erase(c: &rusqlite::Connection, id: &str, from_me: Option<bool>) -> R<bool> {
    let n = c
        .execute(
            "UPDATE messages SET body = '', my_reaction = NULL, their_reaction = NULL, quote_text = NULL, quote_thumb = NULL, deleted = 1
             WHERE id = ?1 AND deleted = 0 AND (?2 IS NULL OR from_me = ?2)",
            params![id, from_me],
        )
        .map_err(db)?;
    if n == 0 {
        return Ok(false);
    }
    let path: Option<Option<String>> =
        c.query_row("SELECT path FROM media WHERE message_id = ?1", params![id], |r| r.get(0)).optional().map_err(db)?;
    if let Some(Some(p)) = path {
        let _ = std::fs::remove_file(p);
    }
    c.execute("DELETE FROM media WHERE message_id = ?1", params![id]).map_err(db)?;
    Ok(true)
}

// ------------------------------------------------------------------ petites valeurs du profil (table kv)

pub(crate) fn kv_get(c: &rusqlite::Connection, k: &str) -> R<Option<String>> {
    c.query_row("SELECT v FROM kv WHERE k = ?1", params![k], |r| r.get::<_, Option<String>>(0))
        .optional()
        .map(Option::flatten)
        .map_err(db)
}

pub(crate) fn kv_newer(c: &rusqlite::Connection, k: &str, at: u64) -> R<bool> {
    let cur: Option<i64> = c.query_row("SELECT at FROM kv WHERE k = ?1", params![k], |r| r.get(0)).optional().map_err(db)?;
    Ok(cur.is_none_or(|cur| (at as i64) > cur))
}

pub(crate) fn kv_set(c: &rusqlite::Connection, k: &str, v: Option<&str>, at: u64) -> R<()> {
    c.execute(
        "INSERT INTO kv (k, v, at) VALUES (?1, ?2, ?3) ON CONFLICT (k) DO UPDATE SET v = excluded.v, at = excluded.at",
        params![k, v, at as i64],
    )
    .map_err(db)?;
    Ok(())
}

/// Message et, s'il y en a une, sa photo ou vidéo.
pub(crate) const SELECT: &str = "SELECT m.id, m.from_me, m.body, m.reply_to, m.sent_at, m.status, m.my_reaction, \
    m.their_reaction, md.kind, md.mime, md.width, md.height, md.duration_ms, md.thumb, md.state, m.deleted, \
    m.quote_text, m.quote_thumb, m.edited_at, md.view_once, md.album_only FROM messages m LEFT JOIN media md ON md.message_id = m.id";

impl Device {
    pub(crate) fn enqueue(&mut self, partner: &str, body: pb::Body, message_id: Option<&str>) -> R<Outgoing> {
        // Accusés, profil, dates, suppressions : rien qui mérite de réveiller le téléphone du partenaire.
        // Une suppression ne réveille pas le téléphone : elle s'appliquera à la prochaine ouverture.
        let urgent = matches!(
            body,
            pb::Body::Text(_)
                | pb::Body::Reaction(_)
                | pb::Body::Media(_)
                | pb::Body::ViewOnce(_)
                | pb::Body::Sticker(_)
                | pb::Body::Letter(_)
                | pb::Body::Moment(_)
                | pb::Body::HistoryRequest(_)
                | pb::Body::HistoryOffer(_)
        );
        let envelope = self.encrypt(partner, &encode(body))?;
        let envelope_id = uuid_v4();
        self.store
            .conn
            .lock()
            .execute(
                "INSERT INTO outbox (envelope_id, kind, body, message_id, created_at, urgent) VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                params![envelope_id, envelope.kind as i64, envelope.body, message_id, now_ms(), urgent as i64],
            )
            .map_err(db)?;
        Ok(Outgoing { envelope_id, envelope, urgent })
    }

    /// Chiffre un message texte, l'ajoute à l'historique (« en attente ») et à la boîte d'envoi.
    pub fn send_text(&mut self, partner: &str, body: &str, reply_to: Option<&str>) -> R<(ChatMessage, Outgoing)> {
        self.send_text_with(partner, body, reply_to, None)
    }

    /// `moment` : réponse à cet instant (le message le cite).
    pub(crate) fn send_text_with(
        &mut self,
        partner: &str,
        body: &str,
        reply_to: Option<&str>,
        moment: Option<&str>,
    ) -> R<(ChatMessage, Outgoing)> {
        let body = body.trim();
        if body.is_empty() || body.len() > MAX_TEXT_BYTES {
            return Err(DeviceError::Protocol("message vide ou trop long".into()));
        }
        let reply_wire = match reply_to {
            Some(r) => Some(unhex(r).filter(|b| b.len() == 16).ok_or(DeviceError::BadMessage)?),
            None => None,
        };
        let id = random16();
        // Heures d'envoi strictement croissantes sur ce téléphone : deux messages envoyés dans la même
        // milliseconde s'affichent toujours dans l'ordre, chez soi comme chez le partenaire.
        let last: Option<i64> = self
            .store
            .conn
            .lock()
            .query_row("SELECT max(sent_at) FROM messages WHERE from_me = 1", [], |r| r.get(0))
            .map_err(db)?;
        let sent_at = now_ms().max(last.map_or(0, |l| l + 1));
        let msg = ChatMessage {
            id: hex(&id),
            from_me: true,
            body: body.to_owned(),
            reply_to: reply_to.map(str::to_owned),
            sent_at,
            status: STATUS_PENDING,
            my_reaction: None,
            their_reaction: None,
            media: None,
            deleted: false,
            quote: None,
            edited_at: None,
        };
        let text =
            pb::Text {
            id: id.to_vec(),
            sent_at: sent_at as u64,
            body: msg.body.clone(),
            reply_to: reply_wire,
            moment: moment.and_then(unhex),
        };
        let tx = self.store.conn.clone();
        let out = tx.atomically(|| {
            self.store
                .conn
                .lock()
                .execute(
                    "INSERT INTO messages (id, from_me, body, reply_to, sent_at, received_at, status) VALUES (?1, 1, ?2, ?3, ?4, ?4, 0)",
                    params![msg.id, msg.body, msg.reply_to, sent_at],
                )
                .map_err(db)?;
            if let Some(mid) = moment {
                crate::space::attach_quote(&self.store.conn.lock(), &msg.id, mid)?;
            }
            self.enqueue(partner, pb::Body::Text(text), Some(&msg.id))
        })?;
        let msg = if moment.is_some() { self.message(&msg.id)?.unwrap_or(msg) } else { msg };
        Ok((msg, out))
    }

    /// Réagit à un message (emoji vide = retirer sa réaction).
    pub fn send_reaction(&mut self, partner: &str, target: &str, emoji: &str) -> R<Outgoing> {
        let wire = unhex(target).filter(|b| b.len() == 16).ok_or(DeviceError::BadMessage)?;
        if emoji.chars().count() > 8 {
            return Err(DeviceError::Protocol("réaction invalide".into()));
        }
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            self.store
                .conn
                .lock()
                .execute(
                    "UPDATE messages SET my_reaction = ?2 WHERE id = ?1 AND deleted = 0",
                    params![target, (!emoji.is_empty()).then_some(emoji)],
                )
                .map_err(db)?;
            self.enqueue(partner, pb::Body::Reaction(pb::Reaction { target: wire, emoji: emoji.to_owned() }), None)
        })
    }

    /// Accusé « distribué » (2) ou « lu » (3) pour des messages reçus. « Lu » les marque aussi lus ici.
    pub fn send_receipt(&mut self, partner: &str, ids: &[String], kind: u8) -> R<Option<Outgoing>> {
        if kind != STATUS_DELIVERED && kind != STATUS_READ {
            return Err(DeviceError::Protocol("accusé invalide".into()));
        }
        let wire: Vec<Vec<u8>> = ids.iter().filter_map(|i| unhex(i).filter(|b| b.len() == 16)).collect();
        if wire.is_empty() {
            return Ok(None);
        }
        let tx = self.store.conn.clone();
        tx
            .atomically(|| {
                if kind == STATUS_READ {
                    let c = self.store.conn.lock();
                    for id in ids {
                        c.execute("UPDATE messages SET status = 3 WHERE id = ?1 AND from_me = 0", params![id]).map_err(db)?;
                    }
                }
                self.enqueue(partner, pb::Body::Receipt(pb::Receipt { kind: kind as u32, ids: wire }), None)
            })
            .map(Some)
    }

    /// Enveloppes encore à déposer, dans l'ordre de création.
    pub fn outbox(&self) -> R<Vec<Outgoing>> {
        let c = self.store.conn.lock();
        let mut st = c.prepare("SELECT envelope_id, kind, body, urgent FROM outbox ORDER BY created_at, rowid").map_err(db)?;
        let rows = st
            .query_map([], |r| {
                Ok(Outgoing {
                    envelope_id: r.get(0)?,
                    envelope: Envelope { kind: r.get::<_, i64>(1)? as u8, body: r.get(2)? },
                    urgent: r.get::<_, i64>(3)? == 1,
                })
            })
            .map_err(db)?;
        rows.collect::<Result<_, _>>().map_err(db)
    }

    /// Le serveur a bien reçu l'enveloppe. Renvoie l'identifiant du message passé à « envoyé », s'il y en a un.
    pub fn outbox_sent(&mut self, envelope_id: &str) -> R<Option<String>> {
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            let c = self.store.conn.lock();
            let mid: Option<Option<String>> = c
                .query_row("SELECT message_id FROM outbox WHERE envelope_id = ?1", params![envelope_id], |r| r.get(0))
                .optional()
                .map_err(db)?;
            c.execute("DELETE FROM outbox WHERE envelope_id = ?1", params![envelope_id]).map_err(db)?;
            let mid = mid.flatten();
            if let Some(m) = &mid {
                c.execute("UPDATE messages SET status = max(status, 1) WHERE id = ?1 AND from_me = 1", params![m]).map_err(db)?;
            }
            Ok(mid)
        })
    }

    /// Déchiffre et applique une enveloppe reçue, de façon atomique et idempotente.
    pub fn receive(&mut self, partner: &str, envelope_id: &str, envelope: &Envelope) -> R<Received> {
        let seen: bool = self
            .store
            .conn
            .lock()
            .query_row("SELECT 1 FROM seen_envelopes WHERE id = ?1", params![envelope_id], |_| Ok(()))
            .optional()
            .map_err(db)?
            .is_some();
        if seen {
            return Ok(Received::Nothing);
        }
        let tx = self.store.conn.clone();
        let result = tx.atomically(|| {
            let plain = self.decrypt(partner, envelope)?;
            let effect = self.apply(&plain)?;
            self.mark_seen(envelope_id)?;
            Ok::<_, DeviceError>(effect)
        });
        match result {
            Ok(e) => Ok(e),
            // Clé du partenaire changée : on garde l'enveloppe, elle sera lue après une nouvelle vérification.
            // Erreur de la base locale : on réessaiera.
            Err(e @ (DeviceError::PartnerKeyChanged | DeviceError::Store(_))) => Err(e),
            // Altérée, rejouée, pré-clé déjà consommée… : écartée définitivement pour ne pas bloquer la file.
            Err(_) => {
                self.mark_seen(envelope_id)?;
                Ok(Received::Rejected)
            }
        }
    }

    fn mark_seen(&self, envelope_id: &str) -> R<()> {
        self.store
            .conn
            .lock()
            .execute("INSERT OR IGNORE INTO seen_envelopes (id, at) VALUES (?1, ?2)", params![envelope_id, now_ms()])
            .map_err(db)?;
        Ok(())
    }

    fn apply(&mut self, plain: &[u8]) -> R<Received> {
        if plain == LEGACY_HELLO {
            return Ok(Received::Nothing);
        }
        if plain.starts_with(crate::invite::HELLO_V2) {
            crate::invite::store_proof(&self.store.conn.lock(), plain)?;
            return Ok(Received::Nothing);
        }
        let data = unpad(plain).ok_or(DeviceError::BadMessage)?;
        let (&version, rest) = data.split_first().ok_or(DeviceError::BadMessage)?;
        let content = if version == FORMAT_V1 { pb::Content::decode(rest).ok() } else { None };
        let Some(body) = content.and_then(|c| c.body) else {
            // Contenu authentique (la session l'a vérifié) mais d'une version plus récente de l'app : on le garde,
            // chiffré dans la base locale, pour le relire après la mise à jour (`reprocess_unknown`).
            if version > FORMAT_V1 || (version == FORMAT_V1 && pb::Content::decode(rest).is_ok()) {
                // Plafond : le partenaire ne peut pas remplir le téléphone de contenus « d'une version future ».
                let c = self.store.conn.lock();
                let n: i64 = c.query_row("SELECT count(*) FROM unknown_contents", [], |r| r.get(0)).map_err(db)?;
                if n < MAX_UNKNOWN_CONTENTS {
                    c.execute("INSERT INTO unknown_contents (plain, at) VALUES (?1, ?2)", params![plain, now_ms()])
                        .map_err(db)?;
                }
                return Ok(Received::Nothing);
            }
            return Err(DeviceError::BadMessage);
        };
        let c = self.store.conn.lock();
        match body {
            pb::Body::Text(t) => {
                let id = id_from_wire(&t.id).ok_or(DeviceError::BadMessage)?;
                let body = t.body.trim().to_owned();
                if body.is_empty() || body.len() > MAX_TEXT_BYTES {
                    return Err(DeviceError::BadMessage);
                }
                let reply_to = t.reply_to.as_deref().and_then(id_from_wire);
                let now = now_ms();
                // Une heure d'envoi absurde (horloge déréglée) est remplacée par l'heure de réception.
                let sent_at = i64::try_from(t.sent_at).ok().filter(|s| (now - 30 * 86_400_000..now + 600_000).contains(s)).unwrap_or(now);
                let n = c
                    .execute(
                        "INSERT OR IGNORE INTO messages (id, from_me, body, reply_to, sent_at, received_at, status) VALUES (?1, 0, ?2, ?3, ?4, ?5, 0)",
                        params![id, body, reply_to, sent_at, now],
                    )
                    .map_err(db)?;
                if n == 0 {
                    return Ok(Received::Nothing);
                }
                if let Some(mid) = t.moment.as_deref().and_then(id_from_wire) {
                    crate::space::attach_quote(&c, &id, &mid)?;
                }
                let m = c
                    .query_row(&format!("{SELECT} WHERE m.id = ?1"), params![id], row_to_message)
                    .map_err(db)?;
                Ok(Received::Message(m))
            }
            pb::Body::Receipt(r) => {
                if r.kind != STATUS_DELIVERED as u32 && r.kind != STATUS_READ as u32 {
                    return Ok(Received::Nothing);
                }
                let mut changed = Vec::new();
                for id in r.ids.iter().filter_map(|b| id_from_wire(b)) {
                    // Le statut ne fait qu'avancer, et seulement pour nos propres messages.
                    let n = c
                        .execute(
                            "UPDATE messages SET status = ?2 WHERE id = ?1 AND from_me = 1 AND status < ?2",
                            params![id, r.kind as i64],
                        )
                        .map_err(db)?;
                    if n > 0 {
                        changed.push(id);
                    }
                }
                Ok(Received::Updated(changed))
            }
            pb::Body::Reaction(r) => {
                let id = id_from_wire(&r.target).ok_or(DeviceError::BadMessage)?;
                if r.emoji.chars().count() > 8 {
                    return Err(DeviceError::BadMessage);
                }
                let n = c
                    .execute(
                        "UPDATE messages SET their_reaction = ?2 WHERE id = ?1 AND deleted = 0",
                        params![id, (!r.emoji.is_empty()).then_some(r.emoji)],
                    )
                    .map_err(db)?;
                Ok(Received::Updated(if n > 0 { vec![id] } else { vec![] }))
            }
            pb::Body::Media(m) => crate::chat_media::apply_media(&c, m, false, false),
            pb::Body::ViewOnce(m) => crate::chat_media::apply_media(&c, m, true, false),
            pb::Body::AlbumMedia(m) => crate::chat_media::apply_media(&c, m, false, true),
            pb::Body::ViewOnceOpened(x) => crate::chat_media::apply_view_once_opened(&c, x),
            pb::Body::Sticker(m) => {
                if m.kind != crate::chat_media::KIND_STICKER as u32 {
                    return Err(DeviceError::BadMessage);
                }
                crate::chat_media::apply_media(&c, m, false, false)
            }
            pb::Body::Edit(e) => {
                let id = id_from_wire(&e.target).ok_or(DeviceError::BadMessage)?;
                let body = e.body.trim().to_owned();
                if body.len() > MAX_TEXT_BYTES {
                    return Err(DeviceError::BadMessage);
                }
                let row: Option<(i64, i64, Option<i64>, Option<i64>)> = c
                    .query_row(
                        "SELECT m.sent_at, m.received_at, m.edited_at, md.kind FROM messages m
                         LEFT JOIN media md ON md.message_id = m.id
                         WHERE m.id = ?1 AND m.from_me = 0 AND m.deleted = 0",
                        params![id],
                        |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?)),
                    )
                    .optional()
                    .map_err(db)?;
                let at = i64::try_from(e.edited_at).unwrap_or(i64::MAX);
                let now = now_ms();
                let ok = match row {
                    // Le partenaire ne modifie que ses propres messages, dans le délai, et la modification la plus
                    // récente l'emporte (deux modifications peuvent arriver dans le désordre après une coupure).
                    // L'heure annoncée doit être plausible (après l'envoi, pas dans le futur) et la modification doit
                    // arriver peu après le message : on ne réécrit pas un vieux message en mentant sur l'heure.
                    Some((sent_at, received_at, edited, kind)) => {
                        editable_kind(kind)
                            && (kind.is_some() || !body.is_empty())
                            && at >= sent_at
                            && at <= now + EDIT_GRACE_MS
                            && at - sent_at <= EDIT_WINDOW_MS + EDIT_GRACE_MS
                            && now - received_at <= EDIT_ARRIVAL_MS
                            && edited.is_none_or(|x| at > x)
                    }
                    None => false,
                };
                if !ok {
                    return Ok(Received::Nothing);
                }
                c.execute("UPDATE messages SET body = ?2, edited_at = ?3 WHERE id = ?1", params![id, body, at]).map_err(db)?;
                Ok(Received::Updated(vec![id]))
            }
            pb::Body::Date(d) => crate::dates::apply_date(&c, d),
            pb::Body::Setting(x) => crate::space::apply_setting(&c, x),
            pb::Body::Picture(x) => crate::space::apply_picture(&c, x),
            pb::Body::Moment(x) => crate::space::apply_moment(&c, x),
            pb::Body::MomentSeen(x) => crate::space::apply_moment_seen(&c, x),
            pb::Body::MomentGone(x) => crate::space::apply_moment_gone(&c, x),
            pb::Body::Album(x) => crate::space::apply_album(&c, x),
            pb::Body::Letter(x) => crate::space::apply_letter(&c, x),
            pb::Body::LetterRead(x) => crate::space::apply_letter_read(&c, x),
            pb::Body::HistoryRequest(x) => crate::transfer::apply_request(&c, x),
            pb::Body::HistoryOffer(x) => crate::transfer::apply_offer(&c, x),
            pb::Body::HistoryDeclined(x) => crate::transfer::apply_declined(&c, x),
            pb::Body::Delete(d) => {
                let id = id_from_wire(&d.target).ok_or(DeviceError::BadMessage)?;
                // Le partenaire ne peut retirer que ses propres messages, jamais les nôtres.
                let n = erase(&c, &id, Some(false))?;
                Ok(Received::Updated(if n { vec![id] } else { vec![] }))
            }
            pb::Body::Profile(p) => {
                let Some(name) = clean_name(&p.name) else { return Err(DeviceError::BadMessage) };
                let newer = kv_newer(&c, "partner_name", p.updated_at)?;
                if newer {
                    kv_set(&c, "partner_name", Some(&name), p.updated_at)?;
                }
                Ok(if newer { Received::Profile } else { Received::Nothing })
            }
            pb::Body::Couple(k) => {
                let date = (!k.together_since.is_empty()).then_some(k.together_since.as_str());
                if date.is_some_and(|d| !valid_date(d)) {
                    return Err(DeviceError::BadMessage);
                }
                let newer = kv_newer(&c, "together_since", k.updated_at)?;
                if newer {
                    kv_set(&c, "together_since", date, k.updated_at)?;
                }
                Ok(if newer { Received::Profile } else { Received::Nothing })
            }
        }
    }

    /// Relit les contenus gardés faute d'être compris par une version précédente de l'app.
    /// Renvoie vrai si quelque chose a changé (à appeler au démarrage).
    pub fn reprocess_unknown(&mut self) -> R<bool> {
        let rows: Vec<(i64, Vec<u8>)> = {
            let c = self.store.conn.lock();
            let mut st = c.prepare("SELECT rowid, plain FROM unknown_contents ORDER BY rowid").map_err(db)?;
            st.query_map([], |r| Ok((r.get(0)?, r.get(1)?))).map_err(db)?.collect::<Result<_, _>>().map_err(db)?
        };
        let mut changed = false;
        for (rowid, plain) in rows {
            let tx = self.store.conn.clone();
            let effect = tx.atomically(|| {
                self.store.conn.lock().execute("DELETE FROM unknown_contents WHERE rowid = ?1", params![rowid]).map_err(db)?;
                // Toujours pas compris : `apply` le remet dans la table.
                self.apply(&plain)
            });
            changed |= !matches!(effect, Ok(Received::Nothing) | Err(_));
        }
        Ok(changed)
    }

    /// Profil du couple vu par ce téléphone.
    pub fn profile(&self) -> R<CoupleProfile> {
        let c = self.store.conn.lock();
        Ok(CoupleProfile {
            my_name: kv_get(&c, "my_name")?,
            partner_name: kv_get(&c, "partner_name")?,
            partner_nickname: kv_get(&c, "partner_nickname")?,
            together_since: kv_get(&c, "together_since")?,
        })
    }

    /// Ton prénom : enregistré ici et envoyé, chiffré, au partenaire.
    pub fn set_my_name(&mut self, partner: &str, name: &str) -> R<Outgoing> {
        let name = clean_name(name).ok_or_else(|| DeviceError::Protocol("prénom vide ou trop long".into()))?;
        let at = now_ms() as u64;
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            kv_set(&self.store.conn.lock(), "my_name", Some(&name), at)?;
            self.enqueue(partner, pb::Body::Profile(pb::Profile { name: name.clone(), updated_at: at }), None)
        })
    }

    /// Surnom donné au partenaire : uniquement sur ce téléphone (vide = retirer).
    pub fn set_partner_nickname(&self, nickname: &str) -> R<()> {
        let nick = if nickname.trim().is_empty() {
            None
        } else {
            Some(clean_name(nickname).ok_or_else(|| DeviceError::Protocol("surnom trop long".into()))?)
        };
        kv_set(&self.store.conn.lock(), "partner_nickname", nick.as_deref(), now_ms() as u64)
    }

    /// Date « ensemble depuis » (« AAAA-MM-JJ », vide = retirer), partagée avec le partenaire.
    pub fn set_together_since(&mut self, partner: &str, date: &str) -> R<Outgoing> {
        let date = date.trim();
        if !date.is_empty() && !valid_date(date) {
            return Err(DeviceError::Protocol("date invalide".into()));
        }
        let at = now_ms() as u64;
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            kv_set(&self.store.conn.lock(), "together_since", (!date.is_empty()).then_some(date), at)?;
            self.enqueue(partner, pb::Body::Couple(pb::Couple { together_since: date.to_owned(), updated_at: at }), None)
        })
    }

    /// Modifie un de ses messages (texte, ou légende d'une photo ou vidéo) dans les 15 minutes qui suivent l'envoi.
    /// La modification part chiffrée chez le partenaire, sans le réveiller (comme WhatsApp).
    pub fn edit_message(&mut self, partner: &str, id: &str, body: &str) -> R<(ChatMessage, Outgoing)> {
        let wire = unhex(id).filter(|b| b.len() == 16).ok_or(DeviceError::BadMessage)?;
        let body = body.trim();
        if body.len() > MAX_TEXT_BYTES {
            return Err(DeviceError::Protocol("message trop long".into()));
        }
        let tx = self.store.conn.clone();
        let out = tx.atomically(|| {
            {
                let c = self.store.conn.lock();
                let row: Option<(i64, Option<i64>)> = c
                    .query_row(
                        "SELECT m.sent_at, md.kind FROM messages m LEFT JOIN media md ON md.message_id = m.id
                         WHERE m.id = ?1 AND m.from_me = 1 AND m.deleted = 0",
                        params![id],
                        |r| Ok((r.get(0)?, r.get(1)?)),
                    )
                    .optional()
                    .map_err(db)?;
                let Some((sent_at, kind)) = row else {
                    return Err(DeviceError::Protocol("on ne peut modifier que ses propres messages".into()));
                };
                if !editable_kind(kind) || (kind.is_none() && body.is_empty()) {
                    return Err(DeviceError::Protocol("ce message ne peut pas être modifié".into()));
                }
                if now_ms() - sent_at > EDIT_WINDOW_MS {
                    return Err(DeviceError::Protocol("le délai pour modifier ce message est passé".into()));
                }
            }
            let at = now_ms();
            self.store
                .conn
                .lock()
                .execute("UPDATE messages SET body = ?2, edited_at = ?3 WHERE id = ?1", params![id, body, at])
                .map_err(db)?;
            self.enqueue(partner, pb::Body::Edit(pb::Edit { target: wire, body: body.to_owned(), edited_at: at as u64 }), None)
        })?;
        let msg = self.message(id)?.ok_or(DeviceError::BadMessage)?;
        Ok((msg, out))
    }

    /// « Supprimer pour moi » : efface le message de ce téléphone seulement (le sien ou celui du partenaire).
    pub fn delete_for_me(&mut self, id: &str) -> R<bool> {
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            let c = self.store.conn.lock();
            // Un envoi pas encore parti est annulé.
            c.execute("DELETE FROM outbox WHERE message_id = ?1", params![id]).map_err(db)?;
            erase(&c, id, None)
        })
    }

    /// « Supprimer pour nous deux » (ses propres messages seulement). Renvoie l'enveloppe à envoyer et, pour une
    /// photo ou vidéo déjà déposée, le nom de l'objet à effacer sur R2.
    pub fn delete_for_both(&mut self, partner: &str, id: &str) -> R<(Outgoing, Option<String>)> {
        let wire = unhex(id).filter(|b| b.len() == 16).ok_or(DeviceError::BadMessage)?;
        let tx = self.store.conn.clone();
        tx.atomically(|| {
            let object_key = {
                let c = self.store.conn.lock();
                let mine: Option<i64> =
                    c.query_row("SELECT from_me FROM messages WHERE id = ?1", params![id], |r| r.get(0)).optional().map_err(db)?;
                if mine != Some(1) {
                    return Err(DeviceError::Protocol("on ne peut supprimer pour les deux que ses propres messages".into()));
                }
                let key: Option<Option<String>> = c
                    .query_row("SELECT object_key FROM media WHERE message_id = ?1", params![id], |r| r.get(0))
                    .optional()
                    .map_err(db)?;
                c.execute("DELETE FROM outbox WHERE message_id = ?1", params![id]).map_err(db)?;
                erase(&c, id, Some(true))?;
                key.flatten()
            };
            let out = self.enqueue(partner, pb::Body::Delete(pb::Delete { target: wire }), None)?;
            Ok((out, object_key))
        })
    }

    /// Historique de la conversation, du plus récent au plus ancien. `before` : (sent_at, id) du dernier message
    /// déjà chargé. Sans les photos ajoutées directement à un album (elles sont dans Souvenirs).
    pub fn messages(&self, before: Option<(i64, String)>, limit: u32) -> R<Vec<ChatMessage>> {
        let c = self.store.conn.lock();
        let (sa, id) = before.unwrap_or((i64::MAX, String::new()));
        let mut st = c
            .prepare(&format!(
                "{SELECT} WHERE (m.sent_at, m.id) < (?1, ?2) AND coalesce(md.album_only, 0) = 0
                 ORDER BY m.sent_at DESC, m.id DESC LIMIT ?3"
            ))
            .map_err(db)?;
        let rows = st.query_map(params![sa, id, limit.min(500)], row_to_message).map_err(db)?;
        rows.collect::<Result<_, _>>().map_err(db)
    }

    pub fn message(&self, id: &str) -> R<Option<ChatMessage>> {
        self.store
            .conn
            .lock()
            .query_row(&format!("{SELECT} WHERE m.id = ?1"), params![id], row_to_message)
            .optional()
            .map_err(db)
    }

    /// Messages reçus pas encore lus.
    pub fn unread(&self) -> R<Vec<String>> {
        let c = self.store.conn.lock();
        let mut st = c
            .prepare(
                "SELECT id FROM messages WHERE from_me = 0 AND status = 0
                   AND id NOT IN (SELECT message_id FROM media WHERE album_only = 1) ORDER BY sent_at",
            )
            .map_err(db)?;
        let rows = st.query_map([], |r| r.get(0)).map_err(db)?;
        rows.collect::<Result<_, _>>().map_err(db)
    }

    /// Oublie les traces d'enveloppes de plus de 60 jours (le serveur supprime les siennes à la réception).
    pub fn purge_seen(&self) -> R<()> {
        self.store
            .conn
            .lock()
            .execute("DELETE FROM seen_envelopes WHERE at < ?1", params![now_ms() - 60 * 86_400_000])
            .map_err(db)?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn remplissage_aller_retour() {
        for n in [0usize, 1, 158, 159, 160, 161, 1000] {
            let v: Vec<u8> = (0..n).map(|i| (i % 251) as u8 + 1).collect();
            let p = pad(v.clone());
            assert_eq!(p.len() % PAD_BLOCK, 0);
            assert!(p.len() > n);
            assert_eq!(unpad(&p).unwrap(), v.as_slice());
        }
        assert!(unpad(&[1, 2, 3, 0, 0]).is_none(), "sans 0x80 final : refusé");
        assert!(unpad(&[0, 0, 0]).is_none());
    }

    #[test]
    fn dates_validees() {
        assert!(valid_date("2022-03-12"));
        assert!(valid_date("2024-02-29"));
        assert!(!valid_date("2023-02-29"), "pas d'année bissextile");
        assert!(!valid_date("2022-13-01"));
        assert!(!valid_date("2022-3-12"));
        assert!(!valid_date("1899-12-31"));
        assert!(!valid_date("abcd-ef-gh"));
    }

    #[test]
    fn uuid_bien_forme() {
        let u = uuid_v4();
        assert_eq!(u.len(), 36);
        assert_eq!(&u[14..15], "4");
        assert!(matches!(&u[19..20], "8" | "9" | "a" | "b"));
    }
}
