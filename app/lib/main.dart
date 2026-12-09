import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'core/perf_log.dart';
import 'core/secure_session_storage.dart';
import 'features/account/account_service.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/login_screen.dart';
import 'features/chat/wallpaper_painter.dart';
import 'features/couple/couple_screens.dart';
import 'features/couple/couple_service.dart';
import 'features/couple/incoming_links.dart';
import 'features/intro/intro_screen.dart';
import 'features/intro/launch_splash.dart';
import 'features/lock/app_lock.dart';
import 'src/rust/frb_generated.dart';
import 'theme/foulov_theme.dart';
import 'theme/theme_mode.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  PerfLog.install();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Dégradé des fonds de conversation (shader), prêt avant d'ouvrir la conversation.
  unawaited(WallpaperAssets.load());
  late final AuthService auth;
  // L'app se prépare pendant que le logo se dessine.
  Future<void> prepare() async {
    // Charge le cœur cryptographique Rust (libsignal, chiffrement des fichiers, base locale chiffrée).
    await RustLib.init();
    // Android : la vraie galerie photo du système (sélection multiple, albums), pas l'explorateur de fichiers.
    final picker = ImagePickerPlatform.instance;
    if (picker is ImagePickerAndroid) picker.useAndroidPhotoPicker = true;
    AppConfig.check();
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
      authOptions: FlutterAuthClientOptions(localStorage: SecureSessionStorage()),
    );
    await AppLock.instance.init();
    // Invitations et liens de retrouvailles touchés dans WhatsApp, SMS, l'appareil photo…
    await IncomingLinks.init();
    await ThemeModeSetting.instance.load();
    auth = AuthService(Supabase.instance.client);
    await auth.loadPending();
    // Code FouLove oublié, sans le verrouillage du téléphone : ce téléphone est remis à zéro, puis déconnecté.
    AppLock.instance.onForgot = () async {
      await AccountService.wipeLocal();
      await auth.signOut();
    };
    PerfLog.mark('app prête');
  }

  runApp(LaunchSplash(prepare: prepare, app: () => FouLovApp(auth: auth)));
}

class FouLovApp extends StatelessWidget {
  const FouLovApp({super.key, required this.auth});

  final AuthService auth;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: ThemeModeSetting.instance,
      builder: (context, mode, _) => MaterialApp(
        title: 'FouLove',
        debugShowCheckedModeBanner: false,
        theme: FouLovTheme.jour,
        darkTheme: FouLovTheme.nuit,
        themeMode: mode,
        // Composants système en français (calendrier, menus Copier/Coller…).
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Le verrou recouvre tout l'écran (navigation comprise), seulement quand quelqu'un est connecté.
        builder: (context, child) => LockGate(active: auth.session != null, child: child ?? const SizedBox()),
        home: _AuthGate(auth: auth),
      ),
    );
  }
}

/// Sans session : intro puis connexion. Avec session : l'espace du couple.
class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.auth});

  final AuthService auth;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  /// Compte déjà affiché : un simple renouvellement de session (jeton rafraîchi, retour du sélecteur de photos…)
  /// ne doit pas fermer les écrans ouverts. Seule une vraie connexion le fait.
  String? _shown;

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    return StreamBuilder<AuthState>(
      stream: auth.changes,
      builder: (context, _) {
        if (auth.session == null) {
          _shown = null;
          // Un code vient d'être envoyé (l'app a été fermée entre-temps) : directement à la saisie du code.
          if (auth.pendingEmail != null) return LoginScreen(auth: auth);
          return Builder(
            builder: (context) => IntroScreen(
              onStart: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LoginScreen(auth: auth))),
              onJoin: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LoginScreen(auth: auth))),
            ),
          );
        }
        // Vient de se connecter : on ferme l'écran de connexion resté au-dessus, puis on oriente vers l'espace du
        // couple. Ensuite, les autres événements de session (jeton rafraîchi) laissent les écrans ouverts tranquilles.
        final id = auth.session?.user.id;
        if (id != _shown) {
          _shown = id;
          WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(context).popUntil((r) => r.isFirst));
        }
        return CoupleGate(
          key: ValueKey(auth.session?.user.id),
          auth: auth,
          couple: CoupleService(Supabase.instance.client),
        );
      },
    );
  }
}
