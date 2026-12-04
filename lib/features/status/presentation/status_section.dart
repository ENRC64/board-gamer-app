import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/event_model.dart';
import '../../../core/models/status_message_model.dart';
import '../../../core/providers/clock_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/date_utils.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/user_repository.dart';
import '../data/status_repository.dart';

/// (Enrico) quick-status auf der startseite, unter der terminkarte.
/// - oben knöpfe zum schnellen bescheidgeben („pünktlich“, „+15 min“ …)
///   und „freitext“ für einen eigenen kurzen text
/// - darunter der verlauf aller meldungen zum termin, neueste oben
/// - alle anderen mitglieder werden über neue meldungen benachrichtigt
///   (das macht `status_notifications.dart`)
///
/// technisch, aufgeteilt in mehrere widgets:
/// - [StatusSection]: überschrift, knöpfe und verlauf zusammen
/// - [QuickStatusBar]: die knöpfe, inkl. senden
/// - [_FreeTextDialog]: dialog für den eigenen text
/// - [StatusFeedList]: der verlauf, live aus firestore
class StatusSection extends ConsumerWidget {
  const StatusSection({super.key, required this.event});

  final EventModel event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    // nach dem abend kann man nichts mehr senden, der verlauf bleibt sichtbar
    final canSend = event.status != EventStatus.completed;

    // profil schon jetzt laden, damit beim senden der anzeigename aus dem
    // profil bereitsteht (nicht der aus dem login-konto)
    // - `ref.watch` startet das laden, der wert wird hier nicht gebraucht
    ref.watch(currentUserProfileProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Quick-Status', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Kurz Bescheid geben, z. B. bei Verspätung. Alle anderen werden '
          'benachrichtigt.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (canSend) QuickStatusBar(event: event),
        const SizedBox(height: AppSpacing.md),
        StatusFeedList(eventId: event.id),
      ],
    );
  }
}

/// knöpfe mit den vorgefertigten meldungen und „freitext“.
/// - `StatefulWidget`, weil es sich merken muss, ob gerade gesendet wird
///   -> solange sind alle knöpfe gesperrt, damit nichts doppelt rausgeht
class QuickStatusBar extends ConsumerStatefulWidget {
  const QuickStatusBar({super.key, required this.event});

  final EventModel event;

  @override
  ConsumerState<QuickStatusBar> createState() => _QuickStatusBarState();
}

class _QuickStatusBarState extends ConsumerState<QuickStatusBar> {
  bool _isSending = false;

  /// name, der bei der meldung angezeigt wird
  /// - zuerst der anzeigename aus dem profil (den kann man dort ändern)
  /// - sonst der aus dem login-konto, zur not „unbekannt“
  String _senderName(String? accountName) {
    final profileName = ref.read(currentUserProfileProvider).value?.displayName;
    return profileName ?? accountName ?? 'Unbekannt';
  }

  Future<void> _send(String text) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) return;

    // den „messenger“ für hinweise vor dem `await` holen
    // -> nach dem warten ist das widget evtl. schon weg, dann darf
    //    `context` nicht mehr benutzt werden
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isSending = true);
    try {
      await ref
          .read(statusRepositoryProvider)
          .send(
            event: widget.event,
            userId: user.uid,
            userName: _senderName(user.displayName),
            text: text,
          );
      messenger.showSnackBar(
        SnackBar(content: Text('Gesendet: „${text.trim()}“')),
      );
    } on Exception catch (error) {
      // z. b. text zu lang oder abend schon vorbei; der text kommt fertig
      // aus dem repository
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      // `finally` läuft immer, ob erfolg oder fehler -> knöpfe wieder frei
      // `mounted`: nur, wenn das widget noch angezeigt wird
      if (mounted) setState(() => _isSending = false);
    }
  }

  /// öffnet den dialog für einen eigenen text und sendet ihn.
  /// - abbrechen oder leerer text -> nichts passiert
  Future<void> _sendFreeText() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _FreeTextDialog(),
    );
    final hasText = text != null && text.trim().isNotEmpty;
    if (hasText) await _send(text);
  }

  @override
  Widget build(BuildContext context) {
    // `Wrap`: knöpfe nebeneinander, bei wenig platz in die nächste zeile
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final preset in StatusMessageModel.presets)
          ActionChip(
            label: Text(preset),
            onPressed: _isSending ? null : () => _send(preset),
          ),
        ActionChip(
          key: const Key('freeTextChip'),
          avatar: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Freitext'),
          onPressed: _isSending ? null : _sendFreeText,
        ),
      ],
    );
  }
}

/// dialog mit einem textfeld für eine eigene meldung.
/// - gibt beim schließen den text zurück, beim abbrechen `null`
/// - der zähler unter dem feld zeigt, wie viele der 140 zeichen noch frei
///   sind (kommt automatisch durch `maxLength`)
class _FreeTextDialog extends StatefulWidget {
  const _FreeTextDialog();

  @override
  State<_FreeTextDialog> createState() => _FreeTextDialogState();
}

class _FreeTextDialogState extends State<_FreeTextDialog> {
  final _textController = TextEditingController();

  // controller belegen speicher und müssen freigegeben werden, sobald der
  // dialog verschwindet
  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Eigene Nachricht'),
      content: TextField(
        key: const Key('freeTextField'),
        controller: _textController,
        autofocus: true, // tastatur geht sofort auf
        maxLength: StatusMessageModel.maxLength,
        decoration: const InputDecoration(hintText: 'z. B. Bringe Chips mit'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
          onPressed: () => Navigator.of(context).pop(_textController.text),
          child: const Text('Senden'),
        ),
      ],
    );
  }
}

/// verlauf der statusmeldungen eines termins, neueste oben, live.
/// - schickt jemand etwas, erscheint es sofort bei allen
/// - zeitangaben wie „vor 5 min.“ aktualisieren sich von selbst, weil die
///   Liste die uhr der app beobachtet
class StatusFeedList extends ConsumerWidget {
  const StatusFeedList({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(statusMessagesProvider(eventId));
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final myUid = ref.watch(authStateProvider).value?.uid;

    return messages.when(
      // kleiner ladekreis statt `LoadingIndicator`, weil die liste nur ein
      // teil der seite ist und nicht den ganzen bildschirm füllt
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Text(
        'Statusmeldungen konnten nicht geladen werden.',
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
      data: (messageList) {
        if (messageList.isEmpty) return const _NoMessagesYet();
        return Card(
          child: Column(
            children: [
              for (final message in messageList)
                _MessageTile(
                  message: message,
                  isMine: message.userId == myUid,
                  now: now,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// hinweis, solange noch niemand etwas geschickt hat.
/// - bewusst klein und in einer zeile statt des großen `EmptyState`
///   -> die liste ist nur ein teil der startseite, die terminkarte darüber
///      soll im vordergrund bleiben
class _NoMessagesYet extends StatelessWidget {
  const _NoMessagesYet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        children: [
          Icon(Icons.chat_bubble_outline, color: theme.colorScheme.outline),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Noch keine Statusmeldungen',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// eine zeile im verlauf: anfangsbuchstabe, text, absender und zeit.
/// - eigene meldungen zeigen „du“ statt des eigenen namens
class _MessageTile extends StatelessWidget {
  const _MessageTile({
    required this.message,
    required this.isMine,
    required this.now,
  });

  final StatusMessageModel message;
  final bool isMine;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = message.userName;
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    final sender = isMine ? 'Du' : name;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        child: Text(initial),
      ),
      title: Text(message.text),
      subtitle: Text('$sender · ${AppDate.ago(message.createdAt, now)}'),
    );
  }
}
