import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../src/rust/api/chat.dart';
import '../space/widgets.dart' show monthsLong;
import 'chat_service.dart';
import 'video_proxy.dart';

/// Peut s'ouvrir dans la visionneuse : photo ou vidéo, ni vue unique, ni supprimée, ni illisible.
bool viewable(ChatMessage m) {
  final md = m.media;
  return md != null &&
      (md.kind == 1 || md.kind == 2) &&
      md.viewOnce == 0 &&
      md.state != 3 &&
      md.state != 4 &&
      !m.deleted;
}

/// Ouvre une photo ou une vidéo en plein écran. On glisse ensuite d'un souvenir à l'autre, comme sur WhatsApp ou
/// Google Photos : `items` donne la suite à parcourir (une grille de Souvenirs, un album), dans l'ordre affiché ;
/// sans `items`, ce sont les photos et vidéos de la conversation, de la plus ancienne à la plus récente.
void openMediaViewer(BuildContext context, ChatService service, ChatMessage m, {List<ChatMessage>? items}) {
  final list = [
    for (final x in items ?? service.messages.reversed)
      if (viewable(x)) x,
  ];
  var at = list.indexWhere((x) => x.id == m.id);
  if (at < 0) {
    list
      ..clear()
      ..add(m);
    at = 0;
  }
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, a, _) => FadeTransition(
        opacity: a,
        child: MediaPager(service: service, items: list, initial: at),
      ),
    ),
  );
}

/// Visionneuse plein écran : on glisse d'un souvenir à l'autre ; pincement ou double toucher pour zoomer ;
/// glisser vers le bas pour fermer ; un toucher masque ou montre la barre.
class MediaPager extends StatefulWidget {
  const MediaPager({super.key, required this.service, required this.items, required this.initial});

  final ChatService service;
  final List<ChatMessage> items;
  final int initial;

  @override
  State<MediaPager> createState() => _MediaPagerState();
}

class _MediaPagerState extends State<MediaPager> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  /// Photo agrandie : on ne change pas de page et on ne ferme pas en glissant (on se déplace dans la photo).
  bool _zoomed = false;

  /// Barre du haut, légende et commandes vidéo.
  bool _chrome = true;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _toggleChrome() => setState(() => _chrome = !_chrome);

  @override
  Widget build(BuildContext context) {
    final m = widget.items[_index];
    final who = m.fromMe ? 'Toi' : widget.service.partnerLabel;
    final photo = m.media!.kind == 1;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Dismissible(
            key: const ValueKey('viewer'),
            direction: _zoomed ? DismissDirection.none : DismissDirection.down,
            onDismissed: (_) => Navigator.of(context).pop(),
            child: PageView.builder(
              controller: _pages,
              physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
              itemCount: widget.items.length,
              onPageChanged: (i) => setState(() {
                _index = i;
                _zoomed = false;
              }),
              itemBuilder: (context, i) {
                final x = widget.items[i];
                return x.media!.kind == 2
                    ? _VideoPage(
                        key: ValueKey('v-${x.id}'),
                        m: x,
                        active: i == _index,
                        chrome: _chrome,
                        onTap: _toggleChrome,
                        onChrome: (on) {
                          if (mounted && _chrome != on) setState(() => _chrome = on);
                        },
                      )
                    : _PhotoPage(
                        key: ValueKey('p-${x.id}'),
                        m: x,
                        service: widget.service,
                        onTap: _toggleChrome,
                        onZoom: (z) {
                          if (mounted && i == _index && z != _zoomed) setState(() => _zoomed = z);
                        },
                      );
              },
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ViewerBar(visible: _chrome, who: who, sentAt: m.sentAt.toInt()),
          ),
          if (photo && m.body.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !_chrome,
                child: AnimatedOpacity(
                  opacity: _chrome ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: _Caption(text: m.body),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(20, 24, 20, 16 + MediaQuery.paddingOf(context).bottom),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [Color(0xB3000000), Color(0x00000000)],
      ),
    ),
    child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.35)),
  );
}

// ===================================================================== photo

class _PhotoPage extends StatefulWidget {
  const _PhotoPage({super.key, required this.m, required this.service, required this.onTap, required this.onZoom});

  final ChatMessage m;
  final ChatService service;
  final VoidCallback onTap;
  final ValueChanged<bool> onZoom;

  @override
  State<_PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<_PhotoPage> with SingleTickerProviderStateMixin {
  // Déchiffrée une seule fois : pas à chaque reconstruction.
  late final Future<Uint8List?> _photo = widget.service.photo(widget.m.id);
  final _zoom = TransformationController();
  late final _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  Animation<Matrix4>? _to;
  Offset _tapAt = Offset.zero;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_changed);
    _anim.addListener(() {
      final t = _to;
      if (t != null) _zoom.value = t.value;
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _changed() {
    final z = _zoom.value.getMaxScaleOnAxis() > 1.01;
    if (z != _zoomed) {
      _zoomed = z;
      widget.onZoom(z);
    }
  }

  /// Double toucher : agrandit là où l'on a touché, ou revient à la photo entière.
  void _doubleTap() {
    const s = 2.5;
    final p = _tapAt;
    final end = _zoomed
        ? Matrix4.identity()
        : (Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(-p.dx * (s - 1), -p.dy * (s - 1), 0));
    _to = Matrix4Tween(
      begin: _zoom.value,
      end: end,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    if (MediaQuery.disableAnimationsOf(context)) {
      _zoom.value = end;
    } else {
      _anim.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: _doubleTap,
      child: InteractiveViewer(
        transformationController: _zoom,
        maxScale: 5,
        child: SizedBox.expand(
          child: Hero(
            tag: 'photo-${m.id}',
            child: FutureBuilder<Uint8List?>(
              future: _photo,
              builder: (context, snap) => Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(
                    snap.data ?? m.media!.thumb,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                  if (snap.connectionState == ConnectionState.done && snap.data == null)
                    const Center(child: CircularProgressIndicator(color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String formatDuration(int ms) {
  final t = Duration(milliseconds: ms);
  return '${t.inMinutes}:${(t.inSeconds % 60).toString().padLeft(2, '0')}';
}

// ===================================================================== vidéo

/// Vidéo d'une page. Lue depuis le serveur local qui la déchiffre à la volée (jamais écrite en clair) ; ouverte
/// seulement quand sa page est affichée, fermée dès qu'on glisse ailleurs.
class _VideoPage extends StatefulWidget {
  const _VideoPage({
    super.key,
    required this.m,
    required this.active,
    required this.chrome,
    required this.onTap,
    required this.onChrome,
  });

  final ChatMessage m;
  final bool active;
  final bool chrome;
  final VoidCallback onTap;
  final ValueChanged<bool> onChrome;

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  VideoPlayerController? _c;
  bool _failed = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    if (widget.active) _open();
  }

  @override
  void didUpdateWidget(_VideoPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _open();
    if (!widget.active && old.active) _close();
    if (widget.active && widget.chrome && !old.chrome) _hideSoon();
  }

  Future<void> _open() async {
    if (_c != null) return;
    try {
      final c = VideoPlayerController.networkUrl(await VideoProxy.url(widget.m.id));
      await c.initialize();
      if (!mounted || !widget.active) {
        await c.dispose();
        return;
      }
      c.addListener(() {
        if (mounted) setState(() {});
      });
      setState(() => _c = c);
      await c.play();
      _hideSoon();
    } catch (e) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _close() {
    _hide?.cancel();
    final c = _c;
    _c = null;
    c?.dispose();
    if (mounted) setState(() {});
  }

  void _hideSoon() {
    _hide?.cancel();
    _hide = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.active && (_c?.value.isPlaying ?? false)) widget.onChrome(false);
    });
  }

  @override
  void dispose() {
    _hide?.cancel();
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            Center(
              child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
            )
          else
            Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(widget.m.media!.thumb, fit: BoxFit.contain, gaplessPlayback: true),
                Center(
                  child: _failed
                      ? const Text('Cette vidéo ne peut pas être lue.', style: TextStyle(color: Colors.white))
                      : widget.active
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Icon(Icons.play_circle_fill_rounded, size: 64, color: Colors.white),
                ),
              ],
            ),
          if (ready)
            IgnorePointer(
              ignoring: !widget.chrome,
              child: AnimatedOpacity(
                opacity: widget.chrome ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: IconButton(
                        iconSize: 64,
                        tooltip: c.value.isPlaying ? 'Pause' : 'Lecture',
                        icon: Icon(
                          c.value.isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () {
                          c.value.isPlaying ? c.pause() : c.play();
                          _hideSoon();
                        },
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: EdgeInsets.fromLTRB(16, 24, 16, 12 + bottom),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Color(0xB3000000), Color(0x00000000)],
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.m.body.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  widget.m.body,
                                  style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.35),
                                ),
                              ),
                            Row(
                              children: [
                                Text(
                                  formatDuration(c.value.position.inMilliseconds),
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: VideoProgressIndicator(
                                    c,
                                    allowScrubbing: true,
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    colors: const VideoProgressColors(
                                      playedColor: Colors.white,
                                      bufferedColor: Colors.white38,
                                      backgroundColor: Colors.white12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  formatDuration(c.value.duration.inMilliseconds),
                                  style: const TextStyle(color: Colors.white, fontSize: 13),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Barre du haut des visionneuses, comme WhatsApp : retour, qui l'a envoyée, et quand.
class ViewerBar extends StatelessWidget {
  const ViewerBar({super.key, required this.visible, required this.who, required this.sentAt});

  final bool visible;
  final String who;
  final int sentAt;

  static String when(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
    final hm = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final day = switch (days) {
      0 => 'Aujourd\'hui',
      1 => 'Hier',
      _ => '${d.day} ${monthsLong[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}',
    };
    return '$day, $hm';
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visible,
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x99000000), Color(0x00000000)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  tooltip: 'Retour',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (who.isNotEmpty)
                        Text(
                          who,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
                        ),
                      Text(when(sentAt), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
