//! Photos et vidéos ajoutées directement à un album (importées du téléphone, comme un album partagé) :
//! chiffrées et envoyées comme les autres, rangées dans Souvenirs, jamais dans la conversation ; elles survivent
//! à la sauvegarde sans réapparaître dans la conversation.

use std::fs;
use std::path::Path;

use foulov_core::chat::Received;
use foulov_core::chat_media::{KIND_PHOTO, KIND_VOICE, NewMedia};
use foulov_core::device::{Device, LocalBundle, PartnerBundle};

const INES: &str = "ines";
const MALIK: &str = "malik";
const KEY: &str = "c/0f2c1a6e-1111-4222-8333-444455556666/0123456789abcdef0123456789abcdef";

fn view(b: &LocalBundle) -> PartnerBundle {
    PartnerBundle {
        registration_id: b.registration_id,
        device_id: b.device_id,
        identity_key: b.identity_key.clone(),
        signed_prekey_id: b.signed_prekey_id,
        signed_prekey: b.signed_prekey.clone(),
        signed_prekey_sig: b.signed_prekey_sig.clone(),
        kyber_prekey_id: b.kyber_prekey_id,
        kyber_prekey: b.kyber_prekey.clone(),
        kyber_prekey_sig: b.kyber_prekey_sig.clone(),
        one_time_prekey: b.one_time_prekeys.first().cloned(),
    }
}

fn couple(dir: &Path) -> (Device, Device) {
    let mut ines = Device::open(&dir.join("ines.db"), &[1; 32]).unwrap();
    let mut malik = Device::open(&dir.join("malik.db"), &[2; 32]).unwrap();
    let ib = ines.generate_bundle(5).unwrap();
    malik.generate_bundle(5).unwrap();
    malik.start_session(INES, &view(&ib)).unwrap();
    (ines, malik)
}

fn photo() -> NewMedia<'static> {
    NewMedia {
        kind: KIND_PHOTO,
        mime: "image/jpeg",
        width: 800,
        height: 600,
        duration_ms: 0,
        thumb: b"miniature",
        caption: "",
        reply_to: None,
    }
}

#[test]
fn photo_d_album_dans_souvenirs_jamais_dans_la_conversation() {
    let dir = tempfile::tempdir().unwrap();
    let d = dir.path();
    let (mut ines, mut malik) = couple(d);
    let plain: Vec<u8> = (0..20_000u32).map(|i| (i * 7 % 251) as u8).collect();

    // Malik importe une photo de son téléphone dans un album.
    let (msg, up) = malik.create_album_media(&d.join("m"), &plain, photo()).unwrap();
    assert!(msg.media.as_ref().unwrap().album_only);
    assert!(malik.messages(None, 50).unwrap().is_empty(), "pas dans la conversation de Malik");
    assert_eq!(malik.media_gallery(None, 50, None).unwrap().len(), 1, "dans ses Souvenirs");
    assert_eq!(malik.message(&msg.id).unwrap().unwrap().id, msg.id, "retrouvable par l'album");

    let r2 = d.join("r2.bin");
    fs::copy(&up.path, &r2).unwrap();
    let o = malik.media_uploaded(INES, &msg.id, KEY).unwrap().unwrap();
    assert!(!o.urgent, "une photo d'album ne réveille pas le téléphone");

    // Inès la reçoit : dans Souvenirs, pas dans la conversation, pas « non lue ».
    let Received::Message(r) = ines.receive(MALIK, &o.envelope_id, &o.envelope).unwrap() else { panic!() };
    assert!(r.media.as_ref().unwrap().album_only);
    assert!(ines.messages(None, 50).unwrap().is_empty(), "pas dans la conversation d'Inès");
    assert!(ines.unread().unwrap().is_empty(), "jamais comptée comme non lue");
    assert_eq!(ines.media_gallery(None, 50, None).unwrap().len(), 1);
    let dl = d.join("dl.part");
    fs::copy(&r2, &dl).unwrap();
    assert!(ines.media_downloaded(&r.id, &dl, &d.join("i")).unwrap());
    assert_eq!(ines.open_media(&r.id).unwrap(), plain);

    // Sauvegarde puis restauration : toujours hors de la conversation.
    let backup = ines.export_backup(&[9; 32]).unwrap();
    let mut fresh = Device::open(&d.join("fresh.db"), &[3; 32]).unwrap();
    let sum = fresh.import_backup(&[9; 32], &backup).unwrap();
    assert_eq!((sum.messages, sum.media), (1, 1));
    assert!(fresh.messages(None, 50).unwrap().is_empty());
    assert!(fresh.message(&r.id).unwrap().unwrap().media.unwrap().album_only);
}

#[test]
fn seules_les_photos_et_videos_vont_dans_un_album() {
    let dir = tempfile::tempdir().unwrap();
    let (_, mut malik) = couple(dir.path());
    let voice = NewMedia { kind: KIND_VOICE, mime: "audio/mp4", ..photo() };
    assert!(malik.create_album_media(&dir.path().join("m"), &[1u8; 500], voice).is_err());
}
