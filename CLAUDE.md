# FouLove — repères pour Claude

Messagerie privée chiffrée de bout en bout pour un couple. Android en test fermé sur Google Play (`org.foulov.app`).

## Règles de travail (demandées par l'utilisateur)
- Toujours répondre en français, simplement.
- Début de session : lire ce fichier et `PROGRESS.md`, puis seulement le code utile à la tâche.
- Retour testeur reçu : l'ajouter dans `PROGRESS.md` (« Retours testeurs ») **avant** de coder.
- Correction ou fonctionnalité terminée : mettre `PROGRESS.md` à jour (quoi, quels fichiers, pourquoi) sans qu'on le demande.
- Fin de tâche : vérifier `CLAUDE.md` et `PROGRESS.md`, puis dire « ✅ Tout est sauvegardé, tu peux faire /clear ».
- Messagerie : reprendre ce que fait WhatsApp plutôt qu'inventer.
- Commits et PR : **jamais** de « Co-Authored-By: Claude » ni de mention de Claude (réglage `.claude/settings.json`,
  crochet local `.git/hooks/commit-msg` qui retire ces lignes ; à recréer sur une nouvelle copie du dépôt).

## Stack
- `app/` Flutter (Dart 3.12). `core/` Rust : chiffrement libsignal, base SQLCipher, médias chiffrés.
- `app/rust/` pont flutter_rust_bridge 2.13 vers `core` (code généré dans `app/lib/src/rust/`).
- `supabase/` : Postgres, Realtime (enveloppes chiffrées), fonctions `media` (liens R2 signés), `push`, `account`.
- Cloudflare R2 : `foulovmedia` (fichiers chiffrés), `foulove-stickers` (pack public de stickers, seau privé).
- `site/` Astro (Vercel), `video/` Remotion, `docs/` (SECURITY.md fait foi pour la crypto).
- Site : direction « Clarté » (blanc, noir, un rouge `#e0123a`, Inter Tight + Inter). App publique sur Play depuis le 18 déc. 2026 (`playLive: true` dans `site/src/site.ts` : badge officiel
  « Disponible sur Google Play », `site/public/img/google-play-fr.png`, à ne pas modifier).
- App : même direction (refonte 9 déc.) : blanc / `#0B0B0C`, un rouge `#E0123A`, Inter + InterDisplay embarquées,
  listes bord à bord, pas d'animation décorative. Couleurs et textes dans `app/lib/theme/foulov_theme.dart` seulement.

## Fichiers clés
- `core/src/chat.rs` : format des messages (protobuf `pb::Body`, ne jamais réutiliser un numéro), réception.
- `core/src/chat_media.rs` (photos, vidéos, vocaux, stickers kind 4), `stickers.rs` (bibliothèque locale), `store.rs` (schéma + migrations).
- `app/lib/features/chat/chat_screen.dart` (conversation), `chat_service.dart` (transport), `stickers.dart` + `sticker_pack.dart`, `media_preview.dart`.
- `app/lib/features/space/personalize_screen.dart` (thème), `chat/bubble_look.dart` (palettes, bulles, fonds),
  `chat/wallpaper_painter.dart` (dégradé Telegram par shader `app/shaders/gradient.frag`, motifs en icônes Material).
- `app/lib/features/letter/` : moteur des lettres repris de l'app Lettre Ouverte (papier par shader `app/shaders/paper.frag`,
  écritures, encres, atelier). Les valeurs `db` du style voyagent avec la lettre : ne jamais les renommer.
- `tools/stickers/` : préparer et déposer le pack de stickers sur R2.
- Fiche Play : `docs/play/2026-12/` (icône, image de présentation, captures 1080×1920, description, guide `index.html`
  = publier en production pas à pas : pays, fiche, release, notes de version, envoi pour examen).
- `app/lib/features/intro/launch_splash.dart` + `app/shaders/heart_draw.frag` : le logo qui se dessine au démarrage
  (carte de progression `assets/splash/heart_map.png`). Le splash natif est volontairement vide (`blank.png`).
- Mesurer : build avec `--dart-define=FOULOV_PERF=true`, lignes `[PERF]` dans logcat (`app/lib/core/perf_log.dart`).
  Mesurer sur un émulateur lancé avec `-gpu host` (FouLove_Essai) : les autres dessinent sur le processeur.

## Commandes
- Rust : `export PATH="$HOME/.rustup/toolchains/stable-aarch64-apple-darwin/bin:$HOME/.cargo/bin:$PATH"` (absent du PATH par défaut).
- Tests : `cd core && cargo test` ; `cd app && flutter analyze lib && flutter test`.
- Pont Rust après changement d'API : `cd app && flutter_rust_bridge_codegen generate`.
- Build : `cd app && flutter build appbundle --release --dart-define-from-file=dart_defines.local.json` (aussi `apk --profile`).
- Fonction serveur : `supabase functions deploy media` (projet déjà lié). Base : `supabase db push`.
- Site : `cd site && vercel deploy --prod` (pas relié à GitHub, déploiement à la main).
- Comptes : l'utilisateur change souvent de compte. Avant un déploiement, vérifier : `supabase projects list`
  (organisation « FouLov », projet `uaxouzccldvjhktcavlk`) et `vercel teams ls` (équipe `fou-lov`, projet `foulove`).
- Tests serveur : `supabase start -x studio,…` puis `supabase migration up --local` et `supabase test db`.
- Recherche web : `~/bin/cherche "requête"` (SearXNG local, OrbStack) ; WebSearch indisponible.

## Pièges connus
- Monter `version:` dans `app/pubspec.yaml` (+N) avant chaque AAB : Play refuse un numéro déjà envoyé.
- Émulateurs : `Pixel_7a` = compte démo Inès/Sami (ne rien supprimer ni envoyer), `Pixel_8` = Made ↔ JOSHUA,
  `FouLove_Essai` = vierge (accueil, connexion). Ils ont la version **profil** (clé debug) : `adb install -r app-profile.apk` garde les données. Un téléphone avec la version Play exige une désinstallation (perte de l'historique local).
- Le téléphone de l'utilisateur (TECNO, ADB sans fil) se reconnecte tout seul : `adb disconnect` avant d'installer.
- Lancer un émulateur détaché (`subprocess.Popen(..., start_new_session=True)`), sinon il meurt avec la tâche.
- Ne pas lancer `flutter analyze`/`test` pendant un build Gradle (casse `GeneratedPluginRegistrant`).
- Retour système : `HomeShell` a son `PopScope` ; la conversation passe par `ChatBack` (pas de PopScope dans `ChatScreen`).
  Un écran à étapes (connexion) ou un premier écran de l'aiguillage (`CoupleGate`) doit dire ce que fait le retour du
  téléphone (`PopScope`), sinon il ferme l'app. Un écran ouvert depuis les réglages se pousse (`Navigator.push`), il ne
  remplace pas l'aiguillage.
- Secrets : `Secret Keys/` (hors git). Ne jamais afficher de valeur ; copie temporaire dans `~/.foulov-r2.env`, à effacer.
- Compat : un nouveau contenu doit avoir son propre numéro protobuf pour que les vieilles versions le gardent (`unknown_contents`).
- Police : tout `TextStyle` du thème doit nommer sa police (`fontFamily: sans`), sinon il retombe sur Roboto.
- Thèmes, couleurs de bulle et fonds (`bubble_look.dart`) sont partagés par index : n'ajouter qu'en fin de liste
  (l'ordre d'affichage se règle avec `ChatTheme.order`).
