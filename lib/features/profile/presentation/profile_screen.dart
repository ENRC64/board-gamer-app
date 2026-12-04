import 'package:board_gamer_app/core/utils/name_utils.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/user_model.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_view.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/user_repository.dart';

/// (Enrico) profil-seite: eigenen namen und adresse ansehen und ändern,
/// außerdem abmelden.
/// - der name ist das, was die anderen in der app von einem sehen
/// - die adresse braucht man, um gastgeber zu sein; fehlt sie, weist ein
///   farbiger hinweis darauf hin
///
/// technisch:
/// - [ProfileScreen]: lädt das profil und entscheidet, was angezeigt wird
///   (laden, fehler, kein profil, formular)
/// - [_ProfileForm]: das formular zum bearbeiten
/// - gespeichert wird über das `UserRepository`, abgemeldet über den
///   `AuthController`
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            tooltip: 'Abmelden',
            icon: const Icon(Icons.logout),
            onPressed: () => _signOut(ref),
          ),
        ],
      ),
      body: profile.when(
        loading: () => const LoadingIndicator(message: 'Profil wird geladen'),
        error: (_, _) => ErrorView(
          message: 'Profil konnte nicht geladen werden.',
          onRetry: () => ref.invalidate(currentUserProfileProvider),
        ),
        data: (user) {
          if (user != null) return _ProfileForm(user: user);

          // konto da, aber kein profil in firestore
          // - kann passieren, wenn bei der registrierung das speichern des
          //   profils schiefging
          // - mit einem tippen wird es aus den daten des kontos angelegt
          final account = ref.watch(authStateProvider).value;
          return EmptyState(
            icon: Icons.person_off_outlined,
            title: 'Noch kein Profil vorhanden',
            message: 'Lege dein Profil an, um Termine ausrichten zu können.',
            actionLabel: 'Profil anlegen',
            onAction: account == null
                ? null
                : () => _createProfileFromAccount(
                    ref,
                    uid: account.uid,
                    email: account.email,
                    displayName: account.displayName,
                  ),
          );
        },
      ),
    );
  }

  /// legt ein profil mit den daten des login-kontos an, adresse noch leer.
  /// - danach erscheint automatisch das formular, weil das profil live
  ///   geladen wird
  Future<void> _createProfileFromAccount(
    WidgetRef ref, {
    required String uid,
    required String? email,
    required String? displayName,
  }) {
    return ref
        .read(userRepositoryProvider)
        .updateProfile(
          uid: uid,
          email: email ?? '',
          displayName: displayName ?? '',
          address: '',
        );
  }
}

/// abmelden; danach springt die app von selbst zum login.
Future<bool> _signOut(WidgetRef ref) =>
    ref.read(authControllerProvider.notifier).signOut();

/// formular zum ändern von name und adresse.
/// - `StatefulWidget`, weil es sich die eingaben und „speichert gerade“
///   merken muss
class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.user});

  final UserModel user;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  final _formKey = GlobalKey<FormState>();

  // `late`: der startwert kommt aus `widget.user`, und darauf kann man erst
  // zugreifen, wenn das objekt fertig gebaut ist
  late final _nameController = TextEditingController(
    text: widget.user.displayName,
  );
  late final _addressController = TextEditingController(
    text: widget.user.address,
  );

  /// solange gespeichert wird, zeigt der knopf einen ladekreis
  bool _isSaving = false;

  // controller belegen speicher und müssen freigegeben werden, sobald das
  // formular verschwindet
  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  /// prüft das formular und speichert name und adresse.
  /// - danach ein kurzer hinweis unten: gespeichert oder fehlgeschlagen
  Future<void> _save() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    setState(() => _isSaving = true);
    // vor dem `await` holen, danach darf `context` evtl. nicht mehr
    // benutzt werden
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(userRepositoryProvider)
          .updateProfile(
            uid: widget.user.uid,
            email: widget.user.email,
            displayName: _nameController.text,
            address: _addressController.text,
          );
      messenger.showSnackBar(
        const SnackBar(content: Text('Profil gespeichert.')),
      );
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Speichern fehlgeschlagen.')),
      );
    } finally {
      // knopf wieder freigeben, aber nur, wenn das formular noch da ist
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // kopf: initialen im kreis, name und e-mail
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: theme.colorScheme.primaryContainer,
                  foregroundColor: theme.colorScheme.onPrimaryContainer,
                  child: Text(initialsOf(widget.user.displayName)),
                ),
                title: Text(widget.user.displayName),
                subtitle: Text(widget.user.email),
              ),
            ),
            if (!widget.user.hasAddress) ...[
              const SizedBox(height: AppSpacing.md),
              const _MissingAddressHint(),
            ],
            const SizedBox(height: AppSpacing.lg),
            TextFormField(
              key: const Key('profileNameField'),
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Anzeigename',
                prefixIcon: Icon(Icons.person_outline),
              ),
              // gleiche regel wie beim registrieren
              validator: (value) => (value == null || value.trim().length < 2)
                  ? 'Bitte einen Namen mit mindestens 2 Zeichen eingeben.'
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              key: const Key('profileAddressField'),
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Adresse (Straße, PLZ, Ort)',
                prefixIcon: Icon(Icons.home_outlined),
              ),
              // eine zeile, wächst bei langen adressen auf zwei
              minLines: 1,
              maxLines: 2,
            ),
            const SizedBox(height: AppSpacing.lg),
            CustomButton(
              key: const Key('profileSaveButton'),
              label: 'Speichern',
              icon: Icons.save_outlined,
              isLoading: _isSaving,
              onPressed: _save,
            ),
            const SizedBox(height: AppSpacing.md),
            CustomButton(
              label: 'Abmelden',
              icon: Icons.logout,
              outlined: true,
              onPressed: () => _signOut(ref),
            ),
          ],
        ),
      ),
    );
  }
}

/// farbiger hinweis, solange keine adresse eingetragen ist.
/// - ohne adresse kann man keinen termin ansetzen, weil niemand wüsste,
///   wohin
/// - eigene farbe (`tertiary`), damit er sich vom rest abhebt, aber nicht
///   wie ein fehler (rot) wirkt
class _MissingAddressHint extends StatelessWidget {
  const _MissingAddressHint();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.info_outline, color: scheme.onTertiaryContainer),
        title: Text(
          'Ohne Adresse kannst du keinen Spieltermin ausrichten.',
          style: TextStyle(color: scheme.onTertiaryContainer),
        ),
      ),
    );
  }
}
