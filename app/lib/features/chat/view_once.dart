import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../src/rust/api/chat.dart';
import 'chat_service.dart';
import 'video_proxy.dart';

/// Vue unique (comme WhatsApp) : la photo ou la vidéo s'ouvre une fois, en plein écran, **sans capture d'écran
/// possible** (ni aperçu dans les apps récentes, Android). Tant que l'écran est ouvert, on la regarde à son rythme
/// (la vidéo se met en pause, se rejoue). En la refermant, ou si l'app passe en arrière-plan, elle est détruite sur
/// ce téléphone et sur le serveur, et l'expéditeur voit « Ouverte ».
///
/// Limite dite honnêtement : rien n'empêche de la photographier avec un autre appareil.
Future<void> openViewOnce(BuildContext context, ChatService service, ChatMessage m) async {
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  try {
    await service.openViewOnce(m.id);
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Cette vue unique a déjà été ouverte.')));
    return;
  }
  await _secure(true);
  try {
    await nav.push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, a, _) => FadeTransition(
          opacity: a,
          child: _ViewOnceScreen(m: m),
        ),
      ),
    );
  } finally {
    await _secure(false);
    await service.closeViewOnce(m.id);
  }
}

Future<void> _secure(bool on) async {
  try {
    await const MethodChannel('foulove/notifications').invokeMethod<void>('secure', on);
  } catch (_) {}
}

class _ViewOnceScreen extends StatefulWidget {
  const _ViewOnceScreen({required this.m});

  final ChatMessage m;

  @override
  State<_ViewOnceScreen> createState() => _ViewOnceScreenState();
}

class _ViewOnceScreenState extends State<_ViewOnceScreen> with WidgetsBindingObserver {
  Uint8List? _photo;
  VideoPlayerController? _video;
  bool _failed = false;
  bool get _isVideo => widget.m.media?.kind == 2;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    try {
      if (_isVideo) {
        final c = VideoPlayerController.networkUrl(await VideoProxy.url(widget.m.id));
        await c.initialize();
        if (!mounted) return c.dispose();
        // Avant, la fin de la vidéo refermait l'écran (et la détruisait) : on ne pouvait ni la revoir ni s'attarder.
        // Comme WhatsApp, elle s'arrête sur sa dernière image avec « Revoir » ; seule la fermeture la détruit.
        c.addListener(() {
          if (mounted) setState(() {});
        });
        setState(() => _video = c);
        await c.play();
      } else {
        final b = await chatOpenMedia(messageId: widget.m.id);
        if (mounted) setState(() => _photo = b);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  bool get _ended {
    final v = _video?.value;
    return v != null && v.isInitialized && !v.isPlaying && v.duration > Duration.zero && v.position >= v.duration;
  }

  Future<void> _toggle() async {
    final c = _video;
    if (c == null || !c.value.isInitialized) return;
    HapticFeedback.selectionClick();
    if (_ended) {
      await c.seekTo(Duration.zero);
      await c.play();
    } else if (c.value.isPlaying) {
      await c.pause();
    } else {
      await c.play();
    }
  }

  // Comme WhatsApp : quitter l'app pendant l'affichage referme (et consomme) la vue unique.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _close();
  }

  bool _closed = false;
  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _video?.dispose();
    _photo = null;
    super.dispose();
  }

  static String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final v = _video;
    final ready = v != null && v.value.isInitialized;
    final paused = ready && !v.value.isPlaying;
    final pad = MediaQuery.paddingOf(context);
    const shade = [Color(0x99000000), Color(0x00000000)];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Le contenu ; toucher une vidéo la met en pause ou la reprend.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _isVideo ? _toggle : null,
              child: Center(
                child: _failed
                    ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Cette vue unique ne peut pas être ouverte.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 16),
                        ),
                      )
                    : _photo != null
                    ? InteractiveViewer(maxScale: 4, child: Image.memory(_photo!, fit: BoxFit.contain))
                    : ready
                    ? AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v))
                    : const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
              ),
            ),
            if (paused)
              Center(
                child: IgnorePointer(
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(color: Color(0x80000000), shape: BoxShape.circle),
                    child: Icon(
                      _ended ? Icons.replay_rounded : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 44,
                    ),
                  ),
                ),
              ),
            // En haut : fermer, et ce que c'est.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: shade),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(4, pad.top + 4, 16, 20),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        tooltip: 'Fermer',
                        onPressed: _close,
                      ),
                      const SizedBox(width: 4),
                      const OnceIcon(size: 24, color: Colors.white),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isVideo ? 'Vidéo à vue unique' : 'Photo à vue unique',
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                            const Text(
                              'Elle disparaît quand tu la fermes.',
                              style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // En bas : la légende, puis la progression de la vidéo (on peut s'y déplacer).
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: widget.m.body.isEmpty && !ready ? const [Colors.transparent, Colors.transparent] : shade,
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 28, 16, pad.bottom + 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.m.body.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            widget.m.body,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.35),
                          ),
                        ),
                      if (ready)
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _toggle,
                              child: Icon(
                                _ended
                                    ? Icons.replay_rounded
                                    : v.value.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _clock(v.value.position),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 24,
                                child: VideoProgressIndicator(
                                  v,
                                  allowScrubbing: true,
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  colors: const VideoProgressColors(
                                    playedColor: Colors.white,
                                    bufferedColor: Color(0x55FFFFFF),
                                    backgroundColor: Color(0x33FFFFFF),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _clock(v.value.duration),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// L'icône de la vue unique, comme WhatsApp : un « 1 » dans un cercle en pointillés (plein quand c'est ouvert).
class OnceIcon extends StatelessWidget {
  const OnceIcon({super.key, this.size = 22, required this.color, this.dashed = true});

  final double size;
  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _OncePainter(color: color, dashed: dashed),
      child: Center(
        child: Text(
          '1',
          style: TextStyle(color: color, fontSize: size * .5, fontWeight: FontWeight.w800, height: 1),
        ),
      ),
    ),
  );
}

class _OncePainter extends CustomPainter {
  _OncePainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * .085;
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - stroke / 2);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    if (!dashed) {
      canvas.drawOval(r, p);
      return;
    }
    // Un cercle presque fermé, ouvert en haut à droite, avec des pointillés sur sa fin (le dessin de WhatsApp).
    const start = -1.25;
    canvas.drawArc(r, start, 4.6, false, p);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(r, start + 4.6 + .28 + i * .42, .14, false, p);
    }
  }

  @override
  bool shouldRepaint(_OncePainter old) => old.color != color || old.dashed != dashed;
}

/// Bulle d'une vue unique, comme WhatsApp : pas d'image, l'icône « 1 », « Photo » ou « Vidéo », puis « Ouverte » ou
/// « Expirée ». Côté destinataire, tant qu'elle n'est pas ouverte, l'icône est pleine de couleur et invite à toucher.
class ViewOnceBubble extends StatelessWidget {
  const ViewOnceBubble({
    super.key,
    required this.m,
    required this.mine,
    required this.fg,
    required this.decoration,
    required this.meta,
    this.quote,
  });

  final ChatMessage m;
  final bool mine;
  final Color fg;
  final Decoration decoration;
  final Widget meta;
  final Widget? quote;

  @override
  Widget build(BuildContext context) {
    final md = m.media!;
    final video = md.kind == 2;
    final what = video ? 'Vidéo' : 'Photo';
    // (titre, sous-titre, active : à ouvrir par moi)
    final (title, sub, active) = switch (md.viewOnce) {
      2 => ('Ouverte', null, false),
      4 => ('Expirée', null, false),
      _ when mine => (what, 'Vue unique', false),
      _ when md.state == 2 => (what, 'Téléchargement…', false),
      _ when md.state == 3 => (what, 'Illisible', false),
      _ => (what, 'Vue unique · touche pour ouvrir', true),
    };
    final done = md.viewOnce == 2 || md.viewOnce == 4;
    final soft = fg.withValues(alpha: .68);
    final accent = mine ? fg : Theme.of(context).colorScheme.primary;
    return Container(
      constraints: BoxConstraints(minWidth: 190, maxWidth: MediaQuery.sizeOf(context).width * .72),
      padding: EdgeInsets.fromLTRB(quote == null ? 10 : 4, quote == null ? 8 : 4, quote == null ? 10 : 4, 6),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?quote,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: quote == null ? 0 : 6, vertical: quote == null ? 0 : 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? accent.withValues(alpha: .12) : fg.withValues(alpha: .08),
                  ),
                  child: md.state == 2 && !mine && !done
                      ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: soft))
                      : OnceIcon(size: 22, color: active ? accent : soft, dashed: !done),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: done ? soft : fg,
                          fontSize: 15.5,
                          fontWeight: done ? FontWeight.w500 : FontWeight.w600,
                          letterSpacing: -.1,
                        ),
                      ),
                      if (sub != null)
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: soft, fontSize: 12.5),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Padding(padding: const EdgeInsets.only(top: 14), child: meta),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
