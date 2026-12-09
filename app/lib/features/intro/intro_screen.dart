import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Accueil de la première ouverture, dans le style du site (« Clarté ») : le logo, une phrase, et les deux portes
/// d'entrée bien visibles (pas de messages d'exemple, demandé par l'utilisateur). Pas de vidéo : l'écran est prêt dès la fin du splash (fond identique),
/// et ses éléments montent une fois, doucement. Avec « réduire les animations », tout est là d'emblée.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onStart, required this.onJoin});

  final VoidCallback onStart;
  final VoidCallback onJoin;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _in.value = 1;
    } else if (!_in.isAnimating && _in.value == 0) {
      _in.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  /// Élément qui apparaît (fondu, petite montée) entre [from] et [from] + 0,45 de l'animation.
  Widget _rise(double from, Widget child) => AnimatedBuilder(
    animation: _in,
    builder: (context, child) {
      final v = Curves.easeOutCubic.transform(((_in.value - from) / .45).clamp(0, 1));
      return Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
      );
    },
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cs = t.colorScheme;
    final night = t.brightness == Brightness.dark;
    final small = MediaQuery.sizeOf(context).height < 700;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (night ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        body: SafeArea(
          // Défilable sur les petits écrans (ou avec un très grand texte) ; sinon tout tient, réparti en hauteur.
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _rise(
                        0,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Image.asset(
                            night ? 'assets/brand/wordmark_night.png' : 'assets/brand/wordmark.png',
                            height: 26,
                            filterQuality: FilterQuality.medium,
                            semanticLabel: 'FouLove',
                          ),
                        ),
                      ),
                      const Spacer(),
                      _rise(
                        .08,
                        Text(
                          'Vos messages ne regardent que vous deux.',
                          style: t.textTheme.displaySmall?.copyWith(fontSize: small ? 30 : 36),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _rise(
                        .16,
                        Text(
                          'La messagerie privée des couples. Messages, photos, vocaux et souvenirs, '
                          'chiffrés sur vos deux téléphones.',
                          style: t.textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant, height: 1.45),
                        ),
                      ),
                      SizedBox(height: small ? 16 : 22),
                      _rise(
                        .24,
                        Row(
                          children: [
                            Icon(Icons.lock_outline_rounded, size: 14, color: cs.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Chiffré de bout en bout. Personne d\'autre, pas même nous.',
                                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      // Deux vrais boutons de même taille, comme l'accueil d'Instagram ou de Threads.
                      _rise(
                        .34,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                              onPressed: widget.onStart,
                              child: const Text('Commencer'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(52),
                                foregroundColor: cs.onSurface,
                                side: BorderSide(color: cs.outline),
                              ),
                              onPressed: widget.onJoin,
                              child: const Text("J'ai un code d'invitation"),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
