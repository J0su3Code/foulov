import 'package:flutter/material.dart';

import '../backup/backup_service.dart';
import '../backup/phrase_screen.dart';
import '../account/danger_screen.dart';
import '../account/links.dart';
import '../account/privacy_screen.dart';
import '../account/report_screen.dart';
import '../lock/app_lock.dart';
import '../../theme/theme_mode.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../space/edit_profile_screen.dart';
import '../space/personalize_screen.dart';
import '../space/widgets.dart';
import 'chat_service.dart';

/// « Notre espace » : prénoms, surnom, date « ensemble depuis », sécurité.
/// Tout est chiffré de bout en bout ou reste sur ce téléphone : le serveur n'en voit rien.
class SpaceScreen extends StatelessWidget {
  const SpaceScreen({super.key, required this.service, required this.onShowSymbols, required this.onSignOut});

  final ChatService service;
  final VoidCallback onShowSymbols;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([service, AppLock.instance]),
      builder: (context, _) {
        final t = Theme.of(context);
        final cs = t.colorScheme;
        final p = service.profile;
        final lock = AppLock.instance;
        final mode = ThemeModeSetting.instance.value;
        final names = '${p.myName ?? 'Toi'} & ${service.partnerLabel}';
        final together = daysTogether(p.togetherSince);
        return Scaffold(
          appBar: AppBar(title: const Text('Réglages')),
          body: ListView(
            padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              // Comme WhatsApp : votre profil en tête, puis les réglages par groupes.
              ListTile(
                contentPadding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
                leading: CoupleAvatar(space: service.space, size: 56),
                title: Text(names, style: t.textTheme.titleMedium),
                subtitle: Text(
                  together == null
                      ? 'Votre photo, votre phrase, votre histoire'
                      : '${frNumber(together)} jours ensemble',
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => EditProfileScreen(chat: service))),
              ),
              const _Section('Vous deux'),
              _Row(
                icon: Icons.person_outline_rounded,
                title: 'Ton prénom',
                value: p.myName ?? 'À renseigner',
                onTap: () => _editText(
                  context,
                  title: 'Ton prénom',
                  initial: p.myName ?? '',
                  help: 'Envoyé chiffré à ton amour. Le serveur ne le voit pas.',
                  onSave: service.setMyName,
                ),
              ),
              _Row(
                icon: Icons.favorite_border_rounded,
                title: 'Comment tu l\'appelles',
                value: p.partnerNickname == null || p.partnerName == null
                    ? (p.partnerNickname ?? p.partnerName ?? 'Ton amour')
                    : '${p.partnerNickname} (${p.partnerName})',
                onTap: () => _editText(
                  context,
                  title: 'Son surnom',
                  initial: p.partnerNickname ?? '',
                  help: 'Visible seulement sur ton téléphone. Laisse vide pour afficher son prénom.',
                  allowEmpty: true,
                  onSave: service.setPartnerNickname,
                ),
              ),
              _Row(
                icon: Icons.event_outlined,
                title: 'Ensemble depuis',
                value: p.togetherSince == null ? 'À renseigner' : _pretty(p.togetherSince!),
                onTap: () => _pickDate(context, p.togetherSince),
              ),
              const _Section('Apparence'),
              ListTile(
                leading: const Icon(Icons.brightness_6_outlined),
                title: const Text('Thème'),
                subtitle: Text(switch (mode) {
                  ThemeMode.light => 'Jour',
                  ThemeMode.dark => 'Nuit',
                  _ => 'Automatique, comme le téléphone',
                }),
                onTap: () => _pickTheme(context, mode),
              ),
              ListTile(
                leading: const Icon(Icons.wallpaper_outlined),
                title: const Text('Fond d\'écran et bulles'),
                subtitle: const Text('Choisis à deux, pour votre conversation'),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => PersonalizeScreen(space: service.space))),
              ),
              const _Section('Sauvegarde'),
              ListenableBuilder(listenable: BackupService.instance, builder: (context, _) => _BackupCard()),
              const _Section('Confidentialité'),
              ListTile(
                leading: const Icon(Icons.shield_moon_outlined),
                title: const Text('Ce que le serveur voit'),
                subtitle: const Text('Ce qui reste entre vous, et pourquoi'),
                onTap: () => PrivacyScreen.open(context),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.wifi_tethering_rounded),
                title: const Text('« En ligne » et « écrit… »'),
                subtitle: const Text('Réciproque : si tu les caches, tu ne vois plus les siens'),
                value: service.showActivity,
                onChanged: service.setShowActivity,
              ),
              const _Section('Sécurité'),
              ListTile(
                leading: Icon(lock.hasPin ? Icons.pin_rounded : Icons.pin_outlined),
                title: const Text('Code FouLove'),
                subtitle: Text(lock.hasPin ? 'Activé, demandé à l\'ouverture' : '6 chiffres, même sans verrouillage'),
                onTap: () => _pin(context),
              ),
              if (lock.supported)
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: const Text('Empreinte ou visage'),
                  subtitle: Text(lock.hasPin ? 'Pour ouvrir plus vite qu\'avec le code' : 'Ou le code du téléphone'),
                  value: lock.biometrics,
                  onChanged: lock.setBiometrics,
                ),
              ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: const Text('Vérifier nos clés'),
                subtitle: const Text('Personne ne s\'est glissé entre vous'),
                onTap: () {
                  Navigator.of(context).pop();
                  onShowSymbols();
                },
              ),
              ListTile(
                leading: const Icon(Icons.restore_rounded),
                title: const Text('Récupérer notre historique'),
                subtitle: const Text('Nouveau téléphone : ton amour te le renvoie'),
                onTap: () async {
                  try {
                    await service.space.requestHistory();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Demande envoyée. Il suffit que ton amour accepte.')),
                      );
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('La demande n\'a pas pu partir. Réessaie.')));
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.sync_rounded),
                title: const Text('Renvoyer notre espace'),
                subtitle: const Text('Si ton amour a changé de téléphone sans sauvegarde'),
                onTap: () async {
                  final n = await service.resyncNow();
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(n == 0 ? 'Rien à renvoyer.' : 'Envoyé ($n éléments).')));
                  }
                },
              ),
              const _Section('Aide'),
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Guide de FouLove'),
                trailing: Icon(Icons.open_in_new_rounded, size: 20, color: cs.onSurfaceVariant),
                onTap: () => openLink(context, Links.guide),
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Signaler un problème'),
                subtitle: const Text('Un abus, la sécurité d\'un enfant, un bug'),
                onTap: () => ReportScreen.open(context),
              ),
              ListTile(
                leading: const Icon(Icons.gavel_rounded),
                title: const Text('Conditions d\'utilisation'),
                trailing: Icon(Icons.open_in_new_rounded, size: 20, color: cs.onSurfaceVariant),
                onTap: () => openLink(context, Links.terms),
              ),
              const _Section('Compte'),
              ListTile(
                leading: const Icon(Icons.logout_rounded),
                title: const Text('Se déconnecter'),
                onTap: () {
                  Navigator.of(context).pop();
                  onSignOut();
                },
              ),
              ListTile(
                leading: Icon(Icons.heart_broken_outlined, color: cs.error),
                title: Text('Fermer notre bulle', style: TextStyle(color: cs.error)),
                subtitle: const Text('Pour vous deux. Ton compte reste'),
                onTap: () => DangerScreen.open(context, deleteAccount: false, partnerName: service.partnerLabel),
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: cs.error),
                title: Text('Supprimer mon compte', style: TextStyle(color: cs.error)),
                subtitle: const Text('Définitif'),
                onTap: () => DangerScreen.open(context, deleteAccount: true, partnerName: service.partnerLabel),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: 13, color: cs.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Prénoms, surnoms et dates sont chiffrés de bout en bout',
                        textAlign: TextAlign.center,
                        style: t.textTheme.bodySmall?.copyWith(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickTheme(BuildContext context, ThemeMode current) async {
    final m = await showDialog<ThemeMode>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Thème'),
        contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
        children: [
          RadioGroup<ThemeMode>(
            groupValue: current,
            onChanged: (v) => Navigator.pop(context, v),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile(value: ThemeMode.system, title: Text('Automatique, comme le téléphone')),
                RadioListTile(value: ThemeMode.light, title: Text('Jour')),
                RadioListTile(value: ThemeMode.dark, title: Text('Nuit')),
              ],
            ),
          ),
        ],
      ),
    );
    if (m != null) await ThemeModeSetting.instance.set(m);
  }

  Future<void> _pin(BuildContext context) async {
    final lock = AppLock.instance;
    if (!lock.hasPin) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PinSetupScreen()));
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Changer le code'),
              onTap: () => Navigator.pop(context, 'change'),
            ),
            ListTile(
              leading: Icon(Icons.lock_open_rounded, color: Theme.of(context).colorScheme.error),
              title: Text('Retirer le code', style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    // Toujours le code actuel d'abord : quelqu'un qui tient le téléphone ouvert ne peut pas le changer.
    if (!await askCurrentPin(context) || !context.mounted) return;
    if (action == 'change') {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PinSetupScreen()));
    } else {
      await lock.removePin();
    }
  }

  Future<void> _pickDate(BuildContext context, String? current) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: current == null ? now : DateTime.tryParse(current) ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: 'Ensemble depuis le…',
    );
    if (d == null || !context.mounted) return;
    final iso =
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await _guard(context, () => service.setTogetherSince(iso));
  }

  Future<void> _editText(
    BuildContext context, {
    required String title,
    required String initial,
    required String help,
    required Future<void> Function(String) onSave,
    bool allowEmpty = false,
  }) async {
    // Le dialogue possède son propre contrôleur : il le libère lui-même, après son animation de fermeture.
    final v = await showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(title: title, initial: initial, help: help),
    );
    if (v == null || (!allowEmpty && v.trim().isEmpty)) return;
    if (!context.mounted) return;
    await _guard(context, () => onSave(v.trim()));
  }

  Future<void> _guard(BuildContext context, Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ce changement n\'a pas pu être enregistré.')));
      }
    }
  }
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.initial, required this.help});

  final String title, initial, help;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _c,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        Text(widget.help, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
      FilledButton(onPressed: () => Navigator.pop(context, _c.text), child: const Text('Enregistrer')),
    ],
  );
}

const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

String _pretty(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// Nombre de jours ensemble (le premier jour compte pour 1).
int? daysTogether(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  if (d == null) return null;
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays + 1;
}

class _Section extends StatelessWidget {
  const _Section(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(padding: EdgeInsets.only(top: 8), child: Divider()),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    ],
  );
}

/// Réglage avec sa valeur dessous, comme dans WhatsApp (« Ton prénom » / « Made »).
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.value, required this.onTap});

  final IconData icon;
  final String title, value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
    onTap: onTap,
  );
}

/// Sauvegarde : activer (phrase de 24 mots), état, sauvegarder maintenant, revoir sa phrase.
class _BackupCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final b = BackupService.instance;
    final cs = Theme.of(context).colorScheme;
    if (!b.enabled) {
      return ListTile(
        leading: Icon(Icons.cloud_off_outlined, color: cs.error),
        title: const Text('Sauvegarde désactivée'),
        subtitle: const Text('Si tu perds ce téléphone, tout serait perdu'),
        trailing: Text(
          'Activer',
          style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600, fontSize: 15),
        ),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BackupSetupScreen())),
      );
    }
    final last = b.last;
    final ago = last == null ? 'pas encore' : _ago(DateTime.now().difference(last));
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.cloud_done_outlined),
          title: const Text('Sauvegarde chiffrée'),
          subtitle: Text(b.error ?? (b.running ? 'Sauvegarde en cours…' : 'Dernière : $ago · chaque jour')),
          trailing: b.running
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : TextButton(
                  onPressed: () async {
                    final ok = await b.backupNow(Supabase.instance.client);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(ok ? 'Sauvegarde chiffrée terminée.' : 'La sauvegarde n\'a pas abouti.'),
                        ),
                      );
                    }
                  },
                  child: const Text('Sauvegarder'),
                ),
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: const Text('Revoir ma phrase de 24 mots'),
          onTap: () async {
            // Si le verrouillage est possible, on demande d'abord l'empreinte ou le code.
            if (!await AppLock.instance.confirm(
              'Confirme pour afficher ta phrase',
              askPin: () => askCurrentPin(context),
            )) {
              return;
            }
            final p = await b.phrase();
            if (p != null && context.mounted) {
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShowPhraseScreen(phrase: p)));
            }
          },
        ),
      ],
    );
  }

  static String _ago(Duration d) {
    if (d.inMinutes < 1) return 'à l\'instant';
    if (d.inHours < 1) return 'il y a ${d.inMinutes} min';
    if (d.inDays < 1) return 'il y a ${d.inHours} h';
    return 'il y a ${d.inDays} jour${d.inDays > 1 ? 's' : ''}';
  }
}
