# Suivi FouLove

## État actuel (10 déc. 2026)
- **Accès production accordé** (10 déc.). AAB de production prêt : **1.0.0+7** (`~/Desktop/FouLove-1.0.0-build7.aab`,
  même clé d'envoi que les précédents). Guide pas à pas : `docs/play/2026-12/index.html` (pays de production, fiche,
  release, notes de version fr-FR, tout envoyer pour examen en une fois). Après la mise en ligne : `playLive: true`
  dans `site/src/site.ts` + `vercel deploy --prod` (à faire quand l'utilisateur le demande), puis `git push`.
- (10 déc., soir) **Envoyé pour examen** : release de production 1.0.0+7, pays et nouvelle fiche, en une fois.
  En attente de l'accord de Google.
- (18 déc.) **FouLove est en production sur Google Play** (fiche publique vérifiée). Site mis à jour et déployé
  (`vercel deploy --prod`, https://foulove.josuecode.com) : `playLive: true`, les boutons « Bientôt sur Google Play »
  sont remplacés par le **badge officiel « Disponible sur Google Play »** (fichier de Google, rogné de sa marge
  transparente : `site/public/img/google-play-fr.png`) dans l'en-tête (40 px, 36 px sous 480 px, caché sous 360 px),
  l'accueil et la section rouge du bas (52 px) ; texte final « Gratuite, sans publicité, sur Android » ; lien Play dans
  le guide. `PlayButton.astro`, `Header.astro`, `index.astro` (boutons centrés), `guide.md`, `site.ts`.
- (18 déc.) Code envoyé sur GitHub (dépôt public) : `refonte-app` poussée et `main` avancée dessus (21 commits,
  vérifiés avant : ni secret, ni e-mail, ni mention de Claude). Reste : plus tard, couper « Allow public access » de
  Realtime quand plus personne n'a la 1.0.0+4.
- Test fermé Google Play. Dernier AAB : **1.0.0+5** (`~/Desktop/FouLove-1.0.0-build5.aab`) : audit de sécurité,
  appairage par lien, vue unique, panneau émojis. Ordre de sortie : site (`vercel deploy --prod`, pour les liens
  d'app) → AAB sur Play → `git push` (le rapport d'audit devient public) → plus tard couper « Allow public access »
  de Realtime quand plus personne n'a la 1.0.0+4.
- Fonctionne : messages chiffrés, photos/vidéos/vocaux, instants, lettres, souvenirs, sauvegarde, thème.
- Ajouté dans 1.0.0+3 / +4 : stickers (pack de 2 037 sur R2 + import + favoris), modification 15 min,
  réponses façon WhatsApp avec saut au message, albums photo, aperçu avant envoi, galerie Android, nouveau thème.
- (9 déc.) Test fermé de 14 jours terminé (plus de 15 testeurs : famille, amis, couples, communautés). Réponses au
  formulaire « Demander l'accès à la production » prêtes : `docs/play/production/index.html` (anglais + traduction, 300 caractères max par champ,
  phrases « à vérifier » à relire). Ensuite : réponse de Google sous ~7 jours, puis version Production (reprendre la 1.0.0+5).

- (9 déc.) **Site refait** (direction « Clarté », maquette `design/site-2026/a-clarte.html`, choisie contre
  `b-nuit.html`) : blanc, encre noire, un seul rouge `#e0123a`, Inter Tight + Inter (`@fontsource-variable`,
  Fraunces et Atkinson retirées). Accueil : trajet d'un message téléphone d'Inès → serveur (bruit chiffré,
  `ServerLog.astro`) → téléphone de Sami (`ChatPhone.astro`, données `src/data/demo.ts`, photos `public/img/demo/`),
  bascule sur téléphone. Pages de texte (`Doc.astro`), en-tête, pied, page d'invitation, image de partage refaites.
  Bouton Play : `playLive` dans `site/src/site.ts` (à passer à `true` à la sortie).
- (9 déc.) Logo de l'utilisateur (« Foulove » au cœur-ruban, originaux `design/logo/`) mis sur le site : mot noir/blanc
  selon le thème (`Logo.astro`, `public/img/logo/`), cœur pour les icônes et la page d'invitation, image de partage
  refaite. Retour : « Bientôt sur Android » chevauchait le logo sur mobile → bouton réduit sous 480 px, caché sous 360 px
  (`Header.astro`). L'icône de l'app (bulle rose) n'a pas changé : à revoir avec la refonte de l'app.
- (9 déc.) Retour : le favicon carré faisait bizarre → cœur seul sur fond transparent (onglet, `favicon.ico` ajouté),
  rond blanc pour les icônes d'écran d'accueil, carré plein seulement pour l'iPhone (iOS arrondit). Passe de détails :
  sommaire replié sur mobile (`Doc.astro`, il occupait tout le premier écran), titres d'onglet sans « FouLove » en double
  et accueil « FouLove, la messagerie privée des couples », « Supprimer mon compte » séparé dans le menu mobile.
- (9 déc.) **Refonte de l'app** (branche `refonte-app`, pas encore dans un AAB). Retour de l'utilisateur : l'app
  « flotte », fait « vite faite », manque de « natif ». Causes trouvées : tout rose (fond crème, puces, bulles en
  dégradé), animations décoratives permanentes (cœurs qui montent, cœur qui bat), cartes à bordure partout, avatars
  génériques, onglet Messages qui cachait la barre, tailles de texte éparpillées en Roboto, sous-titres de 2–3 lignes,
  double « retour » pour quitter, notification qui n'ouvrait pas la conversation. Direction « Clarté » du site :
  - Thème (`theme/foulov_theme.dart`) : blanc / `#0B0B0C`, gris `#F4F4F6`, un seul rouge `#E0123A` ; polices Inter et
    InterDisplay embarquées (`assets/fonts/`, réduites au latin, licence OFL) ; une échelle de texte ; thèmes de tous
    les composants (barres plates, listes bord à bord, puces Google Photos, boutons pilule, feuilles 22 px).
  - Navigation façon WhatsApp (`home_shell.dart`) : 3 onglets Nous / Souvenirs / Lettres avec pastilles ; la
    conversation glisse par-dessus depuis la droite ; retour = conversation → Nous → sortie (plus de « appuie encore ») ;
    une notification touchée ouvre la conversation (`push_service.dart`).
  - Nous (`nous_screen.dart`) : logo, instants en rangée façon statuts, ligne de conversation (aperçu, coches, heure,
    pastille), liste « Vous deux ». Conversation (`chat_screen.dart`) : en-tête WhatsApp (avatar, prénom, état, menu ⋮),
    photos sans cadre, bulles rouges unies. Réglages (`space_screen.dart`) en liste plate par sections. Lettres,
    Souvenirs (grille bord à bord), profil, histoire (chiffres à zéro masqués), confidentialité, QR refaits.
  - Nouveaux défauts partagés, **ajoutés en fin de liste** pour la compatibilité (les anciennes versions gardent les
    index) : thème FouLove = 8 (montré en premier via `ChatTheme.order`), bulle FouLove = 16, fond « Clarté » = 12
    (`bubble_look.dart`, `space_service.dart`). Une ancienne version affiche un autre thème le temps de la mise à jour.
  - Icône : cœur-ruban sur blanc (+ silhouette pour les icônes à thème et la notification, couleur `#E0123A`) ;
    splash blanc/noir avec le cœur (`flutter_launcher_icons.yaml`, `flutter_native_splash.yaml`).
  - Accueil : la vidéo d'intro (rose, bulle irisée) est remplacée par un écran fixe façon site (`intro_screen.dart`) :
    logo, phrase, deux bulles d'exemple, boutons. `assets/intro/` supprimé (−3 Mo) ; `animation/export_app_assets.sh`
    ne sert plus pour l'app. Connexion : vrai logo Google, liens dans la phrase, champs du thème (`login_screen.dart`).
  - Visionneuse photo/vidéo : barre du haut « Toi / prénom · date », un toucher la cache (`media_viewer.dart`).
  - `test/widget_test.dart` réparé (vraie taille d'écran ; vérifie que le fond de l'app = celui du splash) :
    13 tests sur 13 passent.
  - Émulateur `FouLove_Essai` créé (vierge, aucun compte) pour voir l'accueil et la connexion d'un nouvel utilisateur.

## Retours testeurs
### Corrigés
- (25 nov., 1.0.0+5) Appairage confus, les deux créaient une bulle → écran de choix à deux cartes de même poids
  (« J'invite mon amour » / « Mon amour m'a invité(e) »), frises d'étapes en icônes, sortie visible
  « C'est mon amour qui m'a invité(e) » (`couple_screens.dart`). Si les deux ont créé : toucher le lien de l'autre
  remplace la bulle vide (`InvitationReceivedScreen`). Testé sur 2 émulateurs avec 2 comptes jetables (supprimés).
- (25 nov.) Invitation « pas un lien » → vrai lien `https://foulove.josuecode.com/rejoindre/#2.code.empreinte.secret`
  qui ouvre l'app (App Links, `site/public/.well-known/assetlinks.json` avec les 5 empreintes : Play ×3, envoi,
  debug), pages de secours `site/src/pages/rejoindre.astro` et `lien.astro`, réception `incoming_links.dart`
  (paquet `app_links`). Liens de retrouvailles aussi en `…/lien/#empreinte`. Anciens formats acceptés.
  Test : `app/test/invitation_test.dart`.
- (25 nov.) Vue unique demandée → bouton « 1 » dans l'aperçu (`media_preview.dart`), bulle `ViewOnceBubble` et
  écran protégé `view_once.dart` (FLAG_SECURE : capture noire vérifiée), cœur `create_view_once`,
  `view_once_begin/done`, `purge_view_once` (14 jours), protobuf 21/22, colonne `media.view_once`
  (`chat_media.rs`, `store.rs`), exclue de la galerie, des albums et de la sauvegarde. Tests `core/tests/view_once.rs`.
  Vérifié de bout en bout : « Ouverte » chez l'expéditeur, plus de fichier chez le destinataire, 0 objet sur R2.
- (25 nov.) Bouton smiley = stickers → panneau Émojis | Stickers façon WhatsApp (`expression_panel.dart`, paquet
  `emoji_picker_flutter`), ouvre sur les smileys ; l'onglet « Mes stickers » n'a plus l'icône smiley.
- (25 nov.) Risque trouvé avant l'envoi : sans les 7 symboles, un examinateur Google (compte démo, téléphone neuf)
  serait resté bloqué sur l'écran de vérification → bouton « Plus tard » (`VerifyScreen.onLater`,
  `CoupleState.verifyLater`, clé `foulov.verify_later` liée à la clé du partenaire), et la conversation dit
  « clés pas encore vérifiées, touche pour vérifier » (`_E2EBadge`). Une clé **changée** reste bloquante.
  Second cas : un examinateur qui se connecte aux deux comptes sur deux téléphones voit « La clé de ton amour a
  changé » → bouton « Accepter sans vérifier » avec avertissement (comme Signal), clé laissée « non vérifiée ».
  Instructions Play mises à jour (« Plus tard » et « Accepter sans vérifier », 489 caractères avec la phrase) : `docs/play/guide/index.html`
  → **à recopier dans Play Console** (Informations de connexion).
- (25 nov.) Play Console, version 1 sautée : cause trouvée dans l'historique, c'était le **verrou d'orientation**
  portrait de l'écran de recadrage (retiré en 1.0.0+2, commit d4ddcc4), pas la capture d'écran. Rien ne reste.
  Play refuse toujours un numéro de version déjà envoyé, même jamais publié.
- Toucher un vocal ouvrait la visionneuse photo → `chat_screen.dart` (`_tap`, seulement photos/vidéos/stickers).
- Galerie = explorateur de fichiers, pas de sélection multiple → `main.dart` (`useAndroidPhotoPicker`), `media_preview.dart`.
- Pas de stickers → pack R2 (`sticker_pack.dart`, fonction `media` action `stickers`) + import (`stickers.dart`).
- Modifier un message → `core/src/chat.rs` (`Edit`, tag 20, contrôle de l'heure côté réception).
- Design des réponses bizarre → `_QuoteBox` / `_ReplyQuote` dans `chat_screen.dart`, saut via `super_sliver_list`.
- Thème sans aperçu → `personalize_screen.dart` réorganisé comme WhatsApp (pages Bulle / Fond d'écran avec aperçu).
- Stickers trop grands → 1/3 de la largeur (160 px max), heure dessous en pastille (`_StickerBubble`).
### En cours
- (10 déc., retours testeur + **accès production accordé par Google**) À corriger avant la sortie en production :
  1. Demande d'historique : si l'autre n'accepte pas, l'attente tourne à l'infini.
  2. Vue unique (surtout vidéo) : à la fin de la vidéo, l'écran se ferme tout seul. Il faut pouvoir la rejouer tant
     qu'on n'est pas sorti ; c'est la sortie qui la détruit. Et un vrai design pour les messages à vue unique.
  3. En-tête de la conversation parfois bloqué sur « connexion… » alors que la connexion marche. Afficher aussi
     « en ligne » ou « vu il y a N min / à telle heure ».
  4. Coches de lecture : couleur distincte du texte et de la bulle, belle selon les couleurs personnalisées.
  5. Icône des stickers peu reconnaissable : en mettre une vraie (copier les autres) ; panneau façon Telegram →
     onglets écrits « Emoji » et « Stickers ».
  6. Enregistrement vocal : pouvoir l'arrêter et le réécouter avant d'envoyer (aujourd'hui : supprimer ou envoyer).
  7. Corriger d'autres problèmes visibles. Puis dire comment publier en production + guide HTML à jour.
  Fait (pour 1.0.0+7, la version de production) :
  1. **Demande d'historique** : nouveau message chiffré `HistoryDeclined` (protobuf n° 24) envoyé par « Plus tard /
     refuser » ; le nouveau téléphone cesse d'attendre et affiche « Sami n'a pas envoyé l'historique » (OK /
     Redemander). L'attente n'a plus de rond qui tourne : « Demande envoyée il y a 5 min », bouton « Annuler la
     demande », et « Relancer » après 10 min. `core/src/transfer.rs` (`decline_history` prévient l'autre,
     `cancel_history_request`, `HistoryState.waiting_since/declined`), `core/src/chat.rs`, pont `api/space.rs` +
     `api/chat.rs`, `space_service.dart`, `nous_screen.dart` (`_HistoryCard`). Test Rust
     `un_refus_previent_le_nouveau_telephone_qui_cesse_d_attendre`. Une vieille version ignore ce message (sans gêne).
  2. **Vue unique** (`view_once.dart`) : la fin de la vidéo ne ferme plus l'écran ; elle s'arrête sur « Revoir ».
     Toucher = pause / lecture, barre de lecture déplaçable, temps écoulé / durée. Seule la fermeture (ou quitter
     l'app) la détruit. Écran refait : dégradés haut/bas, « Photo à vue unique · Elle disparaît quand tu la fermes ».
     Bulle refaite comme WhatsApp : pastille ronde avec l'icône « 1 » en pointillés (`OnceIcon`), « Photo » +
     « Vue unique · touche pour ouvrir », puis « Ouverte » / « Expirée » en gris.
  3. **« connexion… » bloqué** : vrai bug. Le canal temps réel des messages n'était jamais recréé s'il tombait en
     erreur (réseau coupé, app longtemps en arrière-plan, jeton expiré) : l'en-tête restait sur « connexion… » même
     après le retour du réseau (les messages arrivaient quand même par le rattrapage). Il est maintenant recréé avec
     un délai croissant (2 → 30 s) et tout de suite au retour dans l'app, avec le canal de présence
     (`chat_service.dart`, `_subscribeEnvelopes`, `_scheduleResubscribe`, `_restartLive`). En-tête : « vu aujourd'hui
     à 14:32 », « vu hier à … », « vu le 3 déc. à … » (comme WhatsApp) d'après la dernière présence vue ou son dernier
     message ; rien de plus n'est demandé au serveur. Coupé si « En ligne et écrit… » est désactivé.
  4. **Coches « lu »** : leur propre couleur, choisie selon la couleur de mes bulles (`BubbleLook.readTickOn`) : ciel
     `#9BE7FF` sur rouges/roses/oranges/bruns/gris, menthe `#8FF0C0` sur bleus/violets, citron `#FFE680` sur verts.
     Contraste vérifié sur les 17 couleurs (test). « Envoyé » et « distribué » restent en blanc atténué.
  5. **Stickers** : panneau du bas avec onglets écrits « Émojis » / « Stickers » (Telegram). Icône sticker dessinée
     (`StickerGlyph` dans `stickers.dart` : carré au coin décollé + sourire, comme WhatsApp ; Material n'en a pas),
     dans le menu trombone et l'aperçu de réponse.
  6. **Vocal** : bouton rond rouge « arrêter » pendant l'enregistrement → réécoute (lecture/pause, onde qui se
     remplit, temps), puis supprimer ou envoyer. Au bout de 10 min, l'enregistrement passe en réécoute au lieu de
     partir seul. Lancer un vocal de la conversation met la réécoute en pause. Le fichier en clair est effacé à
     l'envoi ou à la suppression (vérifié sur l'émulateur). `voice.dart` (`finish`, `togglePreview`, `takeDraft`),
     `chat_screen.dart` (`_RecordingBar`).
  7. Autres : « il y a 5 min » avec espace insécable ; vieux test sur appareil (`integration_test/simple_test.dart`)
     qui appelait une fonction supprimée retiré (l'analyse complète est propre).
  Tests : `cargo test` (tout passe), `flutter analyze` sans remarque, 20 tests Flutter (dont `finitions_test.dart`).
  Vérifié sur l'émulateur démo sans rien envoyer : coches, panneau, menu trombone, enregistrement/réécoute/suppression.
  Non vérifiable ici : la reconnexion réelle (DNS des émulateurs cassé) et la carte d'historique (il faut deux
  téléphones) ; à regarder sur les téléphones de test.
- (9 déc., 4e retour, « presque parfait ») À faire avant 1.0.0+6 :
  1. **Logo animé au démarrage** : garder sa forme exacte, mais qu'il « se dessine ».
  2. Vérifier que l'app est **rapide et fluide** (démarrage, défilement, ouverture des écrans).
  3. Relire **tous** les écrans, surtout ceux du début (accueil, connexion, invitation, appairage), pour qu'ils
     fassent « vraie app » et pas « vibe fait ». L'utilisateur regarde les détails.
  - (même jour) Accueil : retirer les deux bulles de message d'exemple pour que « Commencer » et « J'ai un code
    d'invitation » se voient bien.
  Fait :
  - **Splash animé** (`app/lib/features/intro/launch_splash.dart`, shader `app/shaders/heart_draw.frag`) : le vrai
    logo (image `assets/splash/heart_draw.png`, tirée de `LOGO FOULOVE SANS FOND/2.png`) se révèle le long du ruban
    grâce à une carte de progression (`assets/splash/heart_map.png`, 16 bits dans R/G, générée par script). Sa forme
    ne change pas. Durée du tracé : 850 ms. Le splash natif est maintenant vide (`assets/splash/blank.png`, même fond
    blanc ou #0B0B0C) pour éviter un logo fixe juste avant le tracé. Le shader est « chauffé » hors écran, sinon la
    1re image prend ~0,5 s. Le démarrage de l'app (Rust, Supabase…) attend que le logo soit chargé, pour ne pas lui
    voler le processeur. « Réduire les animations » : pas de tracé.
  - Mesures (`PerfLog`, actif seulement avec `--dart-define=FOULOV_PERF=true`) sur l'émulateur FouLove_Essai, GPU du
    Mac (les émulateurs Pixel_8 et Pixel_7a dessinent sur le processeur : leurs temps ne veulent rien dire) :
    app prête vers 0,8 s, logo dessiné et app affichée vers 1,75 s. Le splash ajoute donc ~0,9 s au démarrage à
    froid. Tracé : ~70 images en 1 s, construction < 1 ms. À revérifier sur un vrai téléphone.
  - Accueil (`intro_screen.dart`) : bulles d'exemple retirées ; deux vrais boutons de même taille (52 px), plein
    rouge et contour, comme l'accueil d'Instagram ou de Threads.
  - **Police** (`foulov_theme.dart`) : les styles de texte du corps, des boutons et des légendes n'avaient pas de
    police nommée et retombaient sur **Roboto**. Chaque style nomme maintenant Inter (ou InterDisplay pour les
    titres).
  - Célébration « Votre bulle est née » (`lib/ui/love.dart`) : la pluie de cœurs prenait le gris et l'ambre du thème
    (des taches ternes). Elle prend maintenant les rouges du logo.
  - Relu en captures, jour et nuit : accueil, connexion, e-mail, « Ce que le serveur voit », choix (inviter /
    rejoindre), invitation reçue, rejoindre (scanner), sceller le lien, célébration, clé changée, restauration.
    Le reste était propre ; rien d'autre changé.
- (9 déc., 5e retour) Écran « Vérifier nos clés » (réglages) : pas de bouton retour, et le retour du téléphone fait
  sortir de l'app.
  → Corrigé : l'écran remplaçait toute l'app (aiguillage `CoupleGate`) au lieu de s'ouvrir par-dessus. Il s'ouvre
  maintenant comme une page (`_openVerify` dans `couple_screens.dart`, `VerifyScreen(page: true)`) : flèche retour,
  le retour du téléphone ramène aux Réglages (qui ne se ferment plus avant, `space_screen.dart`), et pas de
  « Votre bulle est née » à la fin. Même chose depuis la conversation (badge chiffré, conversation vide). Si la clé
  de ton amour a changé, c'est l'écran de nouvelle vérification qui s'affiche, comme avant. Vu sur Pixel 8.
- (9 déc., 6e retour, avant la mise à jour Play) Corriger aussi le retour sur « Scellez votre lien » juste après
  l'appairage (ferme l'app), et chercher partout les autres bugs : cette version part sur Play dans quelques minutes.
  Corrigé :
  - « Scellez votre lien » après l'appairage : le retour du téléphone fait « Plus tard » (ou « Continuer » si déjà
    vérifié) au lieu de fermer l'app (`VerifyScreen`, `PopScope`). Test `test/verify_back_test.dart`.
  - Connexion (`login_screen.dart`) : le retour du téléphone remonte d'une étape comme la flèche (code → e-mail →
    choix → accueil) ; avant, il fermait tout l'écran depuis l'e-mail ou le code. Vu sur FouLove_Essai.
  - **Démarrage** (`launch_splash.dart`) : à la fin du fondu, l'app changeait de place dans l'arbre et Flutter la
    reconstruisait de zéro (tout ce qui se lance à l'ouverture tournait deux fois : état du couple, abonnements,
    verrou). Elle garde maintenant sa place. Une erreur de préparation (pendant le tracé) n'est plus perdue :
    message « FouLove n'a pas pu démarrer » au lieu d'un logo figé. Tests `test/launch_splash_test.dart` (le premier
    échouait avec l'ancien code : 2 constructions).
  - Notifications (`push_service.dart`, bug déjà présent avant) : hors ligne, l'enregistrement du jeton échouait
    sans être rattrapé et n'était pas retenté → plus de notifications jusqu'à la prochaine ouverture en ligne.
    Il réessaie maintenant (5 s, 30 s, 2 min, 10 min).
  - Import vers un album (`souvenirs_screen.dart`) : la fenêtre de progression est fermée elle-même (avant :
    « l'écran du dessus », qui pouvait être une conversation ouverte entre-temps par une notification) ; on attend
    qu'elle soit affichée avant de commencer (sinon un échec immédiat la laissait bloquée).
  - Écrans fermés pendant une attente : vocal envoyé même si la conversation se ferme pendant l'arrêt du micro
    (`chat_screen.dart`), collage d'un code ou d'une invitation (`login_screen.dart`, `couple_screens.dart`).
  - Coupures de ligne : espace insécable entre nombre et unité (« 24 h », « 10 minutes », « 24 mots »,
    « 6 chiffres », « 16 ans », jalons de « Notre histoire »…).
  Vérifié sans problème : migrations de la base (colonnes ajoutées seulement), sauvegardes et format des messages
  compatibles avec les anciennes versions, réglages de thème/fond/motif/couleur d'une ancienne version (valeurs
  bornées), lettres (styles inconnus → valeurs par défaut). Tests : Rust 76 ✓, app 17 ✓, analyse propre.
  Parcours sur Pixel 8 (hors ligne) : 4 onglets, conversation, retours, réglages, personnalisation, vérification
  des clés ; sur FouLove_Essai : accueil, connexion, retours. Aucune erreur de l'app dans le journal (seule celle
  de la bibliothèque Supabase hors ligne, sans effet).
  - Version 1.0.0+6.
- (9 déc., retour sur la refonte) L'utilisateur a eu du mal à trouver la messagerie : il veut arriver sur le profil
  du couple (comme avant) et voir d'un coup d'œil où est quoi, sans avoir à lire → accueil « Nous » réorganisé
  (`nous_screen.dart`) : profil du couple en tête (couverture arrondie si elle existe, photo à deux 104 px, prénoms,
  « N jours ensemble » ou pastille « Ajouter votre date »), puis trois gros boutons à icône comme une fiche contact
  WhatsApp : **Message** (rouge, pastille des non-lus), Instant, Lettre (ouvre directement l'écriture). Ensuite les
  sections Messages (dernier message), Instants, Vous deux. Bouton appareil photo de la barre retiré (doublon).
  Vu sur Pixel 8 (sans couverture, jour et nuit) et sur le compte démo Pixel_7a (avec couverture et date).
- (9 déc., 2e retour) Le profil du couple reste « caché » : il veut atterrir sur la couverture plein écran et la
  photo de profil, la bio dessous comme l'app actuelle, les infos importantes (dates). Consigne : **copier** ce que
  font bien les apps connues (profils X, Facebook, Instagram, WhatsApp), ne rien inventer.
  → Accueil refait en copiant ces apps (`nous_screen.dart`) : couverture bord à bord sous la barre d'état (gris +
  « Ajouter une couverture » sans photo, comme Facebook), bouton réglages rond sombre posé dessus, photo de profil qui
  chevauche à gauche (anneau rouge = instant à voir, comme une story), « Modifier » en bouton contour à droite (X) ;
  prénoms, bio, lignes d'infos à icône (ensemble depuis le…, prochaine date), chiffres façon X (jours, messages,
  photos) ; boutons Message / Instant / Lettre façon Instagram ; ronds des instants ; puis lignes WhatsApp
  (conversation, lettres, flamme, Notre histoire). La barre devient pleine avec les prénoms en défilant (comme X).
  Les grosses tuiles inventées de la version précédente sont retirées. Vu sur Pixel 8 et compte démo, jour et nuit.
- (9 déc., 3e retour, accueil validé « beaucoup mieux ») Plan de travail, dans l'ordre :
  1. Navigation : **Messages dans la barre du bas** comme les autres apps (plus de bouton Message sur le profil) ;
     boutons éparpillés qui mènent au même endroit (surtout les réglages) → un seul chemin par chose.
  2. Émojis : touche **effacer** dans le panneau sans ouvrir le clavier ; une action de trop pour retrouver ses
     émojis → copier WhatsApp (icônes, comportements).
  3. Souvenirs : pouvoir **créer un album et importer** photos et vidéos depuis Souvenirs (retour d'utilisateurs) ;
     **glisser** d'une photo à l'autre dans la visionneuse.
  4. Lettres : reprendre la mise en forme de l'app « Lettre ouverte » de l'utilisateur (`~/Desktop/PROJETS/APPLICATIONS/`).
  5. Intérieur : fonds d'écran, bulles, couleurs, motifs à refaire « réels et sérieux », finitions dignes d'une vraie app.
  6. Relire tout soi-même avant de rendre ; donner une note honnête du côté « natif ».
  - ✅ 1 fait : barre du bas Nous · Messages (pastille des non-lus, ouvre la conversation par-dessus) · Souvenirs ·
    Lettres (`home_shell.dart`). Profil : plus de bouton Message ni de ligne de conversation ni de rappel des lettres
    (ils ont leur onglet), boutons « Partager un instant » / « Écrire une lettre » (`nous_screen.dart`). Réglages :
    un seul chemin (roue de l'accueil) ; dans la conversation, toucher le nom → profil du couple (onglet Nous),
    menu ⋮ façon WhatsApp « Voir le profil · Photos et vidéos · Fond d'écran » (`chat_screen.dart`) ; section
    « Vous deux » des Réglages retirée (déjà dans « Modifier », `space_screen.dart`).
  - ✅ 2 fait (copié sur WhatsApp) : panneau `expression_panel.dart` avec barre du bas 🔍 · Émojis/Stickers · ⌫ ;
    ⌫ efface l'émoji entier avant le curseur, appui long = en continu ; recherche d'émoji (ligne de résultats + champ,
    « coeur » trouve « cœur ») ; se rouvre sur la dernière catégorie (récents la 1re fois s'il y en a). L'action de trop
    venait du champ qui perdait le focus : maintenant le champ garde son curseur pendant que le panneau est ouvert
    (clavier « aucun », `chat_screen.dart`), toucher le champ ramène le clavier, retour ferme le panneau.
    Testé sur Pixel 8 (rien envoyé).
  - ✅ 3 fait (copié sur les albums partagés de Google Photos et la visionneuse WhatsApp) :
    - **Importer du téléphone dans un album** : « Nouvel album » → titre → l'album est créé et s'ouvre sur
      « Ajouter à l'album » (feuille : Galerie du téléphone / Vos messages) ; aussi via le bouton + d'un album et le
      bouton « Ajouter des photos » d'un album vide (`souvenirs_screen.dart`). Les photos et vidéos importées sont
      préparées comme à l'envoi (réencodées, sans métadonnées), chiffrées, envoyées à l'autre, rangées dans Souvenirs
      et l'album, **jamais dans la conversation** (ni compteur de non-lus, ni notification). Barre de progression
      « 3 sur 12 ».
    - Cœur : nouveau contenu `AlbumMedia` = **numéro protobuf 23** (une ancienne version le met de côté au lieu de
      l'afficher dans la conversation), colonne `media.album_only` (migration), `create_album_media(_file)`, exclus de
      `messages()` et `unread()`, gardé par la sauvegarde (champ 13 de `bpb::Media`) et le transfert d'historique.
      Pont : `chat_create_album_media`. Test `core/tests/album_media.rs` (2 tests) ; `cargo test` : tout passe.
      L'album peut arriver avant ses photos : elles y apparaissent à leur arrivée (`SpaceService.onAlbumMedia`).
    - **Visionneuse en carrousel** (`media_viewer.dart`, `MediaPager`) : on glisse d'une photo/vidéo à l'autre
      (Souvenirs et albums dans l'ordre de la grille, conversation de la plus ancienne à la plus récente), double
      toucher = zoom là où on touche, pincement, glisser en bas = fermer (bloqués quand la photo est agrandie), la
      vidéo ne se lit que sur sa page. Barre « Toi / prénom · date » mise à jour à chaque page.
    - **Bug trouvé en testant** (existait avant la refonte) : à chaque événement de session Supabase (jeton
      rafraîchi, retour du sélecteur de photos…), `main.dart` refermait **tous les écrans ouverts** (`popUntil`) — on
      pouvait être éjecté d'un album ou d'une lettre en cours. Maintenant seulement à une vraie connexion
      (`_AuthGateState._shown`).
    - Testé : glisser/zoom/fermer sur Pixel 8 (Souvenirs et conversation) ; feuille + sélecteur Android sur le compte
      démo, annulés à chaque fois (rien envoyé). **Pas testé de bout en bout** : l'import réel (il enverrait à l'autre
      téléphone) et la lecture d'une vidéo dans le carrousel (aucune vidéo sur les émulateurs) → à essayer sur les
      téléphones de l'utilisateur.
  - ✅ 4 fait : **mise en forme des lettres reprise de l'app Lettre Ouverte** (moteur copié dans
    `app/lib/features/letter/` : `letter_style.dart`, `paper_look.dart`, `paper_assets.dart`, `letter_painters.dart`,
    `ink_text.dart`, `letter_sheet.dart` ; shader `app/shaders/paper.frag`, carte `assets/papers/paper_map.webp`
    gardée **sans perte** — compressée, le grain changeait trop —, écritures Literata, Caveat, Homemade Apple,
    Shadows Into Light, Courier Prime réduites au latin dans `assets/fonts/letters/` avec leurs licences).
    - Écrire (`letters_screen.dart`) : on écrit directement sur la feuille (date, titre souligné, signature) ; en bas
      l'**atelier** (`letter/atelier.dart`) Papier · Écriture · Encre · Stylo · Lignes · Bords · Pli, chaque
      échantillon dessiné par le vrai moteur ; au-dessus du clavier **B / I / U** (`**gras**`, `*italique*`,
      `__souligné__`, marques pâles à l'écriture, retirées à la lecture). Le dernier style est retenu
      (`foulov.letter_style`), le brouillon reste le temps de la session. Mentions `@pseudo` retirées (inutiles à deux).
    - Lire : la lettre s'affiche sur sa feuille, encre de plume qui s'épuise, grain du papier ; les anciennes
      lettres (sans style) sur la feuille par défaut ; pas de signature en double si la lettre finit par le prénom.
    - Cœur : `pb::Letter.style` = **champ 6** (une ancienne version l'ignore et montre la lettre simple ; les marques
      `**` y restent visibles), colonne `letters.style` (migration), `send_styled_letter`, filtre `clean_style`
      (style étrange ignoré), sauvegarde (champ 9) et renvoi des lettres. Test `lettre_mise_en_forme`.
    - La nuit, la feuille est éclairée par une lampe (`SheetLight.lamp`, comme Lettre Ouverte) au lieu d'un blanc cru.
    - Testé : lecture et atelier sur le compte démo, frappe + gras sur Pixel 8 ; rien envoyé.
  - ✅ 5 fait : **fonds, motifs, couleurs et bulles refaits sur WhatsApp et Telegram** (fini les dessins « faits main ») :
    - Dégradés : le **vrai calcul de Telegram** (4 couleurs, poids (0,9 − distance)⁴, léger tourbillon) dans un
      shader `app/shaders/gradient.frag`, avec les **palettes de Telegram** (Cashmere, Wewak, Amethyst, Ice…). Le
      dégradé glisse d'un cran (animé) à chaque message envoyé, comme Telegram. Grain d'un demi-niveau contre les bandes.
    - Couleurs unies douces comme WhatsApp (Sable = le beige de WhatsApp, Lin, Sauge, Brume…).
    - Motifs : de **vraies icônes au trait** (police Material), semées sans alignement (échantillonnage de Poisson sur
      une tuile qui se raccorde), tournées, tailles variées : Quotidien, Amour, Pour toujours, Voyage, Nature, Nuit,
      Musique, Fête, Pois (trame régulière). Le jour, teinte plus sombre du fond (formule de Telegram) ; la nuit sur
      un dégradé, fond noir et motif qui laisse voir le dégradé (comme Telegram).
    - Bulles : 17 couleurs franches lisibles en blanc, en grille comme « Couleur de la discussion » de WhatsApp ;
      styles **Uni / Dégradé** seulement (dégradé discret d'une même teinte, plus de halo) ; « Verre » et « Contour »
      retirés (affichés unis s'ils étaient choisis).
    - Thèmes retouchés + 5 nouveaux (Prairie, Améthyste, Océan, Miel, Pierre) ; « Classique » = WhatsApp (sable,
      gribouillis, vert). Page « Fond d'écran » : Par défaut · Votre photo, puis Dégradés, puis Couleurs unies, coche
      sur le choisi, motif actuel montré sur chaque fond.
    - Index partagés gardés (on n'a fait que retoucher teintes et noms, et ajouter à la fin) : une ancienne version
      affiche un fond inconnu en uni et un motif inconnu sans motif. Fichiers : `chat/bubble_look.dart`,
      `chat/wallpaper_painter.dart` (nouveau), `space/personalize_screen.dart`, `main.dart` (chargement du shader).
    - Vu sur le compte démo (jour et nuit) et Pixel 8 (défilement fluide de la grille) ; aucun thème appliqué.
  - ✅ 6 relu (9 déc.) : tour complet jour et nuit sur le compte démo et Pixel 8 (accueil, conversation, Souvenirs,
    Lettres, personnalisation). Note « natif » donnée à l'utilisateur : environ 8/10 (détail dans la conversation).
- Refonte de l'app sur `refonte-app` : à valider par l'utilisateur, puis 1.0.0+6. Pas encore revus en détail :
  visionneuse d'instants, création d'instant, écrans d'appairage (besoin d'un compte neuf), verrou, phrase de 24 mots.
  À essayer sur de vrais téléphones (ça enverrait à l'autre) : import dans un album, vidéo dans le carrousel, envoi
  d'une lettre mise en forme, appliquer un thème (le fond change chez les deux).

### À faire / à vérifier
- (9 déc., soir) **Fiche Play à refaire** pour la nouvelle app (1.0.0+6 en examen, accès production demandé le matin) :
  icône 512 (nouveau logo), image de présentation 1024×500, captures (compte démo, sans rien envoyer), description.
  Guide pas à pas dans le navigateur pour remplir la console. Ne pas oublier les détails.
  Fait (`docs/play/2026-12/`) : `icone-512.png` (= `app/assets/icon/full.png`), `image-presentation-1024x500.png`,
  8 captures 1080×1920 (conversation, Nous, thèmes, souvenirs, lettre, histoire, nuit, serveur) sur le compte démo
  (Pixel_7a, rien envoyé ; mode démo d'Android ; l'émulateur sans DNS affichait « connexion… », remplacé sur les 2
  captures de conversation par « en ligne », même police, taille et gris que l'app), `description.txt` (14 thèmes,
  17 couleurs, 9 motifs vérifiés dans le code), guide `index.html` (textes à copier, ordre, quand envoyer).
  **Conseil donné** : enregistrer dans la console sans envoyer pour examen tant que la 1.0.0+6 et l'accès production
  sont en examen (aide Google : un nouvel envoi peut renvoyer l'app en fin de file). `docs/GOOGLE-PLAY.md` corrigé
  (captures 1080×1920, pas 1080×2400 que Play refuse).
  Corrigés en route (partiront en 1.0.0+7) : milliers « 1 395 » (l'espace fine U+202F ne se voyait pas,
  `widgets.dart` `frNumber`), « en ligne » de l'aperçu du thème en gris comme la conversation
  (`personalize_screen.dart`), espaces insécables « 1 semaine », « 1 mois » (`story_screen.dart`).
- Vérifier sur un vrai téléphone la réception d'un sticker et d'une modification (testé seulement côté envoi).
- Une fois vu : en-tête « hors ligne » après démarrage à froid de l'émulateur, réglé par une relance de l'app. Cause non cherchée.

## Audit de sécurité (25 nov. 2026) — serveur **en production**, app dans la prochaine version
Rapport : `docs/revue/2026-11-revue-securite.md` ; `docs/SECURITY.md` passé en v0.2 (§5, §7, §8, §11).
- 7 symboles retirés (truquables par un serveur malveillant, 42 bits) : `core/src/sas.rs` supprimé ; vérification
  par invitation complète, QR ou liens `foulove:id:` → `couple_screens.dart` (`VerifyScreen`, `KeyChangeScreen`).
- `mark_verified(partenaire, clé)` : ne vérifie que la clé contrôlée (`store.rs`, `device.rs`, pont `device.rs`).
- « Code oublié » : verrou du téléphone, sinon remise à zéro (`app_lock.dart`, `main.dart`). Délais du code :
  exposant borné, erreur comptée avant la vérification, horloge monotone (`app/test/app_lock_test.dart`).
- Instant ne remplace plus une photo existante (`chat_media.rs` `insert_remote`, test dans `space.rs`).
- Transfert : clé vérifiée exigée dans le cœur (`offer_history(partner, dir)`), archive filtrée, abandon après échec
  (`transfer.rs`, `backup.rs`, test `une_archive_aux_noms_pieges_est_filtree`).
- Plafond des contenus inconnus (2 000), `temp_store = MEMORY`, clé SQLCipher effacée (`zeroize`).
- Serveur : migration `20261125120000_quotas.sql` (plafonds enveloppes + R2, verrou d'appairage), quota appelé par
  la fonction `media` (`take_media_quota`), tests `quotas.test.sql`. **Déployé le 25 nov.** (migrations + fonction
  `media`), compatible avec l'app 1.0.0+4.
- Android : `allowBackup=false` + `data_extraction_rules.xml` ; build release refusé sans `key.properties`.
- Site : `guide.md`, `securite.md` mis à jour (à déployer après le push GitHub, la page renvoie vers le rapport).
- Canal des enveloppes passé en privé (`chat_service.dart`, migration `…_canal_enveloppes_prive.sql` déployée,
  test `canaux.test.sql`). **Quand plus aucun testeur n'a la 1.0.0+4** : couper Supabase Realtime → Settings →
  « Allow public access » (aujourd'hui actif ; le couper avant casserait la réception en direct des anciennes versions).
- Formulation : « audité » (audit du code réalisé avec Claude) ; audit indépendant = prochaine étape (choix de
  l'utilisateur, `docs/AUDIT.md`).
- Site et GitHub : pas encore envoyés (le site renvoie au rapport sur GitHub) → à faire avec la 1.0.0+5.
- Les nouveaux écrans ne sont pas encore testés sur téléphone : à faire avec la prochaine version.

## Décisions
- 7 symboles supprimés (choix de l'utilisateur : personne ne les comparait) ; seuls les liens/QR/invitation vérifient.
- Stickers hébergés sur R2, pas dans l'app : l'AAB resterait > 200 Mo (limite Play). Seau privé, liens signés par lots (pas besoin d'accès public Cloudflare).
- Pas Supabase Storage (choix de l'utilisateur ; quota de téléchargement limité).
- Stickers et modifications sous de nouveaux numéros protobuf (19, 20) : les anciennes versions les gardent et les affichent après mise à jour.
- Fenêtre de modification 15 min (WhatsApp) ; refus si l'heure annoncée est invraisemblable ou si la modification arrive plus d'un jour après le message.
- Bibliothèque de stickers dans la base SQLCipher du téléphone, non sauvegardée pour l'instant.

## Prochaines étapes
- Idées de l'utilisateur pour plus tard (9 déc.) : suivi des règles pour le couple (calcul, rappels), jeux à deux en direct.
- Envoyer la demande d'accès à la production (9 déc.), attendre la réponse de Google, puis publier en Production.
- Possible : inclure la bibliothèque de stickers dans la sauvegarde ; animations dans la grille du pack (miniatures fixes aujourd'hui).
