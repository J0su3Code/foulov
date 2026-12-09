import 'package:flutter/material.dart';

import '../../src/rust/api/device.dart';
import '../../src/rust/api/space.dart';
import '../../theme/foulov_theme.dart';
import '../chat/chat_screen.dart' show messageSnippet;
import '../chat/chat_service.dart';
import '../chat/space_screen.dart';
import '../dates/reminders.dart';
import 'edit_profile_screen.dart';
import 'letters_screen.dart' show WriteLetter;
import 'moments.dart';
import 'story_screen.dart';
import 'widgets.dart';

/// « Nous » : l'accueil. On arrive sur votre profil de couple (photo, prénoms, jours ensemble), comme la fiche d'un
/// contact sur WhatsApp, avec trois gros boutons à icône : Message (rouge, avec les non-lus), Instant, Lettre.
/// Pas besoin de lire pour trouver la conversation. Dessous : le dernier message, vos instants, et « Vous deux »
/// (prochaine date, lettres qui attendent, flamme, votre histoire).
class NousScreen extends StatelessWidget {
  const NousScreen({
    super.key,
    required this.chat,
    required this.onOpenChat,
    required this.onOpenLetters,
    required this.onShowSymbols,
    required this.onSignOut,
  });

  final ChatService chat;
  final VoidCallback onOpenChat, onOpenLetters, onShowSymbols, onSignOut;

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    return ListenableBuilder(
      listenable: Listenable.merge([chat, space]),
      builder: (context, _) {
        final cs = context.cs;
        final since = parseIso(chat.profile.togetherSince);
        final flame = space.stats?.flameDays ?? 0;
        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                title: Image.asset(
                  context.night ? 'assets/brand/wordmark_night.png' : 'assets/brand/wordmark.png',
                  height: 24,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: 'FouLove',
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.settings_outlined),
                    tooltip: 'Réglages',
                    onPressed: () =>
                        _push(context, SpaceScreen(service: chat, onShowSymbols: onShowSymbols, onSignOut: onSignOut)),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              SliverList.list(
                children: [
                  _HistoryCard(chat: chat),
                  _Profile(
                    chat: chat,
                    since: since,
                    onEdit: () => _push(context, EditProfileScreen(chat: chat)),
                  ),
                  _Actions(
                    unread: chat.messages.where((m) => !m.fromMe && m.status == 0 && !m.deleted).length,
                    onMessage: onOpenChat,
                    onMoment: () => composeMoment(context, space),
                    onLetter: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => WriteLetter(chat: chat))),
                  ),
                  const _Header('Messages'),
                  _Conversation(chat: chat, onTap: onOpenChat),
                  const _Header('Instants'),
                  _MomentsRow(chat: chat),
                  const _Header('Vous deux'),
                  _NextDate(chat: chat),
                  if (space.unreadLetters > 0)
                    _Row(
                      leading: const GlowIcon(Icons.mail_outline_rounded, accent: true),
                      title: space.unreadLetters == 1
                          ? 'Une lettre de ${chat.partnerLabel} t\'attend'
                          : '${space.unreadLetters} lettres de ${chat.partnerLabel} t\'attendent',
                      onTap: onOpenLetters,
                      trailing: _Count(space.unreadLetters),
                    ),
                  if (flame > 0)
                    _Row(
                      leading: GlowIcon(Icons.local_fire_department_rounded, accent: space.stats?.flameToday ?? false),
                      title: '$flame ${flame == 1 ? 'jour' : 'jours'} de flamme',
                      subtitle: (space.stats?.flameToday ?? false)
                          ? 'Vous vous êtes écrit tous les deux aujourd\'hui'
                          : 'Écrivez-vous tous les deux avant minuit',
                      onTap: () => _flameInfo(context),
                    ),
                  _Row(
                    leading: const GlowIcon(Icons.auto_stories_outlined),
                    title: 'Notre histoire',
                    subtitle: 'Votre rencontre, vos dates, vous en chiffres',
                    onTap: () => _push(context, StoryScreen(chat: chat)),
                  ),
                  SizedBox(height: 28),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_outline_rounded, size: 13, color: cs.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Text(
                            'Chiffré de bout en bout, rien que vous deux',
                            style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _flameInfo(BuildContext context) {
    final s = chat.space.stats!;
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_fire_department_rounded, size: 54, color: context.love.gold),
              const SizedBox(height: 8),
              Text(
                '${s.flameDays} ${s.flameDays == 1 ? 'jour' : 'jours'} de flamme',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                s.flameToday
                    ? 'Vous vous êtes écrit tous les deux aujourd\'hui. La flamme brille !'
                    : 'Écrivez-vous tous les deux avant minuit pour garder votre flamme allumée.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.cs.onSurfaceVariant, height: 1.4),
              ),
              const SizedBox(height: 10),
              Text('Votre record : ${s.bestFlame} jours', style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

String _togetherLabel(DateTime since) {
  final n = DateTime.now().difference(DateTime(since.year, since.month, since.day)).inDays;
  if (n <= 0) return 'Premier jour ensemble';
  return '${frNumber(n)} ${n == 1 ? 'jour' : 'jours'} ensemble';
}

/// Vos instants, comme les statuts de WhatsApp : ronds de photo, anneau rouge pour ce qui n'est pas encore vu.
class _MomentsRow extends StatelessWidget {
  const _MomentsRow({required this.chat});

  final ChatService chat;

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    final cs = context.cs;
    Widget item({required Widget child, required String label, String? sub, required VoidCallback onTap}) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 78,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              child,
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
              ),
              if (sub != null) Text(sub, maxLines: 1, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
    Widget preview(Moment m, {required bool ring}) => Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring ? cs.primary : cs.outline, width: ring ? 2.5 : 1.5),
      ),
      child: ClipOval(
        child: SizedBox.square(
          dimension: 56,
          child: m.kind == 4
              ? DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: MomentStyles.of(m.style))),
                  child: const Icon(Icons.format_quote_rounded, color: Colors.white),
                )
              : Image.memory(m.media!.thumb, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ),
    );
    final mine = space.mine, theirs = space.theirs;
    String since(Moment m) => ago(m.createdAt).replaceFirst('il y a ', '');
    return SizedBox(
      height: 112,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          item(
            label: 'Toi',
            sub: mine.isEmpty ? 'Ajouter' : since(mine.last),
            onTap: () => mine.isEmpty ? composeMoment(context, space) : openMoments(context, space, mine: true),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (mine.isEmpty)
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: context.love.surface2),
                    child: Icon(Icons.add_rounded, color: cs.onSurface, size: 28),
                  )
                else
                  preview(mine.last, ring: false),
                if (mine.isNotEmpty)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: GestureDetector(
                      onTap: () => composeMoment(context, space),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cs.primary,
                          border: Border.all(color: cs.surface, width: 2),
                        ),
                        child: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (theirs.isNotEmpty)
            item(
              label: chat.partnerLabel,
              sub: since(theirs.last),
              onTap: () => openMoments(context, space, mine: false),
              child: preview(theirs.last, ring: space.theirsUnseen),
            ),
          if (theirs.isEmpty && mine.isEmpty)
            SizedBox(
              width: 220,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 22, 0, 0),
                child: Text(
                  'Un instant de ta journée, visible 24 h, rien que par vous deux.',
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.38),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Historique entre vos téléphones : sa demande (accepter / refuser), notre demande en attente, l'arrivée, le résultat.
/// Proposé aussi tant que ce téléphone n'a presque rien (nouveau téléphone sans phrase de récupération).
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.chat});

  final ChatService chat;

  @override
  Widget build(BuildContext context) {
    final space = chat.space;
    final h = space.history;
    final name = chat.partnerLabel;
    final cs = context.cs;
    // Bandeau d'information en haut de l'accueil, sur un gris léger (comme les annonces de WhatsApp).
    Widget card(IconData icon, String title, String body, {List<Widget> actions = const [], bool busy = false}) =>
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: LoveCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: busy
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                          : Icon(icon, color: cs.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 3),
                          Text(body, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant, height: 1.38)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
                ] else
                  const SizedBox(height: 4),
              ],
            ),
          ),
        );
    Future<void> guard(Future<void> Function() f) async {
      try {
        await f();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Ça n\'a pas marché. Vérifie ta connexion et réessaie.')));
        }
      }
    }

    if (space.historyImported != null) {
      return card(
        Icons.check_circle_rounded,
        'Votre historique est de retour ♡',
        '${space.historyImported} messages retrouvés. Les photos et vidéos se retéléchargent peu à peu.',
        actions: [TextButton(onPressed: space.dismissHistoryImported, child: const Text('Super'))],
      );
    }
    if (h.asked) {
      return FutureBuilder<bool>(
        future: deviceIsVerified(partner: chat.partnerId),
        builder: (context, snap) {
          final verified = snap.data ?? false;
          return card(
            Icons.devices_rounded,
            '$name demande votre historique',
            verified
                ? 'Son nouveau téléphone n\'a pas vos échanges. Si tu acceptes, ils lui sont envoyés chiffrés '
                      '(messages, photos, vidéos, lettres).'
                : 'Vérifiez d\'abord vos clés (vos liens, dans les réglages) : l\'historique ne part que vers '
                      'un téléphone vérifié.',
            actions: [
              TextButton(onPressed: () => guard(space.declineHistory), child: const Text('Refuser')),
              const SizedBox(width: 6),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
                onPressed: verified ? () => guard(space.acceptHistory) : null,
                child: const Text('Envoyer'),
              ),
            ],
          );
        },
      );
    }
    if (h.incoming) {
      return card(
        Icons.download_rounded,
        'Votre historique arrive…',
        'Envoyé chiffré par le téléphone de $name. Garde l\'app ouverte quelques instants.',
        busy: true,
      );
    }
    if (h.waiting) {
      return card(
        Icons.hourglass_top_rounded,
        'Demande envoyée',
        '$name doit l\'accepter sur son téléphone. Votre historique arrivera ensuite tout seul.',
        busy: true,
      );
    }
    final since = chat.coupleSince;
    final oldBubble = since == null || DateTime.now().difference(since) > const Duration(days: 1);
    if (chat.messages.length < 3 && oldBubble) {
      return card(
        Icons.restore_rounded,
        'Nouveau téléphone ?',
        'Récupère votre historique depuis le téléphone de $name : il lui suffira d\'accepter.',
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
            onPressed: () => guard(space.requestHistory),
            child: const Text('Le demander'),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

class _NextDate extends StatelessWidget {
  const _NextDate({required this.chat});

  final ChatService chat;

  @override
  Widget build(BuildContext context) {
    final list = upcoming(chat.dates, chat.profile.togetherSince, DateTime.now(), birthdays: chat.birthdays);
    if (list.isEmpty) return const SizedBox.shrink();
    final u = list.first;
    final n = u.daysLeft(DateTime.now());
    return _Row(
      leading: GlowIcon(u.birthday ? Icons.cake_outlined : Icons.event_outlined, accent: n <= 1),
      title: u.title,
      subtitle: frDate(u.next, weekday: true, year: u.next.year != DateTime.now().year),
      trailingText: n == 0 ? 'Aujourd\'hui' : (n == 1 ? 'Demain' : 'Dans $n j'),
      trailingAccent: n <= 1,
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StoryScreen(chat: chat))),
    );
  }
}

/// La conversation, comme une ligne de la liste WhatsApp : photo, prénom, heure du dernier message ;
/// en dessous l'aperçu (avec les coches si c'est toi), « écrit… », et le nombre de messages non lus.
class _Conversation extends StatelessWidget {
  const _Conversation({required this.chat, required this.onTap});

  final ChatService chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final last = chat.messages.firstOrNull;
    final unread = chat.messages.where((m) => !m.fromMe && m.status == 0 && !m.deleted).length;
    final muted = cs.onSurfaceVariant;
    Widget preview;
    if (chat.partnerTyping) {
      preview = Text(
        'écrit…',
        style: TextStyle(fontSize: 15, color: cs.primary, fontWeight: FontWeight.w500),
      );
    } else if (last == null) {
      preview = Text('Écris votre premier message', style: TextStyle(fontSize: 15, color: muted));
    } else {
      final (icon, text) = messageSnippet(last);
      final strong = unread > 0;
      final color = strong ? cs.onSurface : muted;
      preview = Row(
        children: [
          if (last.fromMe && !last.deleted) ...[
            Icon(
              switch (last.status) {
                0 => Icons.schedule_rounded,
                1 => Icons.check_rounded,
                _ => Icons.done_all_rounded,
              },
              size: 17,
              color: last.status >= 3 ? cs.primary : muted,
            ),
            const SizedBox(width: 3),
          ],
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 4)],
          Expanded(
            child: Text(
              text.replaceAll('\n', ' '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                color: color,
                fontWeight: strong ? FontWeight.w500 : FontWeight.w400,
                fontStyle: last.deleted ? FontStyle.italic : null,
              ),
            ),
          ),
        ],
      );
    }
    return Semantics(
      button: true,
      label: unread > 0
          ? 'Conversation avec ${chat.partnerLabel}, $unread message${unread > 1 ? 's' : ''} non lu${unread > 1 ? 's' : ''}'
          : 'Conversation avec ${chat.partnerLabel}',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              CoupleAvatar(space: chat.space, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            chat.partnerLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -.2),
                          ),
                        ),
                        if (last != null)
                          Text(
                            listTime(last.sentAt),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: unread > 0 ? cs.primary : muted,
                              fontWeight: unread > 0 ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(child: preview),
                        if (unread > 0) ...[const SizedBox(width: 8), _Count(unread)],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Heure d'une ligne de liste, comme WhatsApp : « 20:21 », « Hier », « mardi », « 12/03/25 ».
String listTime(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  String two(int n) => n.toString().padLeft(2, '0');
  if (days <= 0) return '${two(d.hour)}:${two(d.minute)}';
  if (days == 1) return 'Hier';
  if (days < 7) return weekdays[d.weekday - 1];
  return '${two(d.day)}/${two(d.month)}/${two(d.year % 100)}';
}

/// Pastille ronde du nombre de non-lus.
class _Count extends StatelessWidget {
  const _Count(this.n);

  final int n;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 22),
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: context.cs.primary, borderRadius: BorderRadius.circular(11)),
    child: Text(
      n > 99 ? '99+' : '$n',
      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

/// Titre de groupe de l'accueil.
class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
    child: Text(
      text,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.cs.onSurfaceVariant),
    ),
  );
}

/// Ligne de l'accueil : icône, titre, sous-titre, et à droite une valeur ou un chevron.
class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.trailingText,
    this.trailingAccent = false,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? trailingText;
  final bool trailingAccent;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
        child: Row(
          children: [
            SizedBox(width: 44, child: Center(child: leading)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: -.15),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  trailingText!,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: trailingAccent ? cs.primary : cs.onSurfaceVariant,
                  ),
                ),
              ),
            if (trailing != null) Padding(padding: const EdgeInsets.only(left: 8), child: trailing),
            if (trailing == null && onTap != null)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant.withValues(alpha: .7)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Votre profil de couple en tête de l'accueil : la couverture si vous en avez une, la photo à deux au centre,
/// vos prénoms et vos jours ensemble. Toucher ouvre « Notre profil ».
class _Profile extends StatelessWidget {
  const _Profile({required this.chat, required this.since, required this.onEdit});

  final ChatService chat;
  final DateTime? since;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final space = chat.space;
    final me = chat.profile.myName ?? 'Toi';
    final hasCover = space.cover != null;
    const avatar = 104.0;
    final picture = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle),
      child: CoupleAvatar(space: space, size: avatar, onTap: onEdit),
    );
    return Column(
      children: [
        if (hasCover)
          SizedBox(
            height: 150 + avatar / 2 + 4,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                GestureDetector(
                  onTap: onEdit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        height: 150,
                        width: double.infinity,
                        child: PictureView(space: space, picture: space.cover, fallback: const SizedBox()),
                      ),
                    ),
                  ),
                ),
                Positioned(bottom: 0, child: picture),
              ],
            ),
          )
        else
          Padding(padding: const EdgeInsets.only(top: 8), child: picture),
        const SizedBox(height: 12),
        InkWell(
          onTap: onEdit,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                Text(
                  '$me & ${chat.partnerLabel}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                if (since != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.favorite_rounded, size: 15, color: cs.primary),
                      const SizedBox(width: 6),
                      Text(
                        _togetherLabel(since!),
                        style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500),
                      ),
                    ],
                  )
                else
                  // Pas encore de date : une invitation courte, à la place du compteur.
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: context.love.soft, borderRadius: BorderRadius.circular(99)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 16, color: cs.primary),
                        const SizedBox(width: 4),
                        Text(
                          'Ajouter votre date',
                          style: TextStyle(fontSize: 13.5, color: cs.primary, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Les trois gestes du quotidien, en gros boutons à icône (comme les boutons d'une fiche contact WhatsApp) :
/// écrire (rouge, avec les non-lus), partager un instant, écrire une lettre.
class _Actions extends StatelessWidget {
  const _Actions({required this.unread, required this.onMessage, required this.onMoment, required this.onLetter});

  final int unread;
  final VoidCallback onMessage, onMoment, onLetter;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    Widget tile(IconData icon, String label, VoidCallback onTap, {bool primary = false, int badge = 0}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Semantics(
          button: true,
          label: badge > 0 ? '$label, $badge non lu${badge > 1 ? 's' : ''}' : label,
          excludeSemantics: true,
          child: Material(
            color: primary ? cs.primary : context.love.surface2,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                height: 80,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Badge(
                      isLabelVisible: badge > 0,
                      label: Text(badge > 99 ? '99+' : '$badge'),
                      backgroundColor: primary ? Colors.white : cs.primary,
                      textColor: primary ? cs.primary : Colors.white,
                      offset: const Offset(10, -6),
                      child: Icon(icon, size: 26, color: primary ? Colors.white : cs.onSurface),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: primary ? Colors.white : cs.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 20, 11, 4),
      child: Row(
        children: [
          tile(Icons.chat_bubble_rounded, 'Message', onMessage, primary: true, badge: unread),
          tile(Icons.photo_camera_outlined, 'Instant', onMoment),
          tile(Icons.edit_outlined, 'Lettre', onLetter),
        ],
      ),
    );
  }
}
