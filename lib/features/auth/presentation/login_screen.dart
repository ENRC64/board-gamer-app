import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/custom_button.dart';
import 'auth_controller.dart';

/// (Enrico) erster screen der app: anmelden oder neues konto anlegen.
/// - beides auf einer seite mit umschalter oben
///   -> wer zum ersten mal kommt, muss keinen extra-link suchen
/// - beim registrieren kommt nur das feld „anzeigename“ dazu; unter dem
///   namen sehen die anderen einen in der gruppe
/// - eingaben werden vor dem absenden geprüft (leer, e-mail-format,
///   passwortlänge) -> fehler stehen direkt unter dem feld
///
/// technisch:
/// - `StatefulWidget`, weil sich der screen merken muss, welcher modus
///   aktiv ist und ob das passwort sichtbar ist
/// - die textfelder hängen an `TextEditingController`s, die den
///   eingegebenen text halten
/// - absenden übernimmt der [AuthController]; nach erfolgreicher anmeldung
///   wechselt der router von selbst zur startseite
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  /// schlüssel des formulars: damit lassen sich alle felder auf einmal
  /// prüfen (`validate()`)
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  /// `true` = registrieren, `false` = anmelden
  bool _isRegisterMode = false;

  /// passwort als punkte anzeigen; das auge-symbol schaltet um
  bool _hidePassword = true;

  // controller belegen speicher und müssen freigegeben werden, sobald der
  // screen verschwindet
  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// prüft das formular und meldet an bzw. registriert.
  /// - ist ein feld ungültig, zeigt flutter den fehler dort an und es wird
  ///   nichts abgeschickt
  Future<void> _submit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final controller = ref.read(authControllerProvider.notifier);
    if (_isRegisterMode) {
      await controller.signUp(
        email: _emailController.text,
        password: _passwordController.text,
        displayName: _nameController.text,
      );
    } else {
      await controller.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;

    return Scaffold(
      // `SafeArea`: nichts unter kamera-loch oder statusleiste
      body: SafeArea(
        // `Center` + `SingleChildScrollView`: formular mittig, bei offener
        // tastatur aber scrollbar
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            // auf tablets nicht über die ganze breite ziehen
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(isRegisterMode: _isRegisterMode),
                    const SizedBox(height: AppSpacing.lg),
                    _buildModeSwitch(isLoading: isLoading),
                    const SizedBox(height: AppSpacing.lg),
                    if (_isRegisterMode) ...[
                      _buildNameField(),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _buildEmailField(),
                    const SizedBox(height: AppSpacing.md),
                    _buildPasswordField(),
                    if (authState.hasError) ...[
                      const SizedBox(height: AppSpacing.md),
                      _ErrorText(message: authState.error.toString()),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    CustomButton(
                      key: const Key('submitButton'),
                      label: _isRegisterMode ? 'Konto anlegen' : 'Anmelden',
                      isLoading: isLoading,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // teile des formulars
  // ---------------------------------------------------------------------------

  /// umschalter „anmelden | registrieren“; gesperrt, solange abgeschickt
  /// wird
  Widget _buildModeSwitch({required bool isLoading}) {
    return SegmentedButton<bool>(
      segments: const [
        ButtonSegment(value: false, label: Text('Anmelden')),
        ButtonSegment(value: true, label: Text('Registrieren')),
      ],
      selected: {_isRegisterMode},
      onSelectionChanged: isLoading
          ? null
          : (selection) => setState(() => _isRegisterMode = selection.first),
    );
  }

  Widget _buildNameField() {
    return TextFormField(
      key: const Key('nameField'),
      controller: _nameController,
      decoration: const InputDecoration(
        labelText: 'Anzeigename',
        prefixIcon: Icon(Icons.person_outline),
      ),
      // „weiter“-taste auf der tastatur springt ins nächste feld
      textInputAction: TextInputAction.next,
      validator: (value) => (value == null || value.trim().length < 2)
          ? 'Bitte einen Namen mit mindestens 2 Zeichen eingeben.'
          : null,
    );
  }

  Widget _buildEmailField() {
    return TextFormField(
      key: const Key('emailField'),
      controller: _emailController,
      decoration: const InputDecoration(
        labelText: 'E-Mail',
        prefixIcon: Icon(Icons.mail_outline),
      ),
      // tastatur mit @-zeichen; passwort-manager erkennen das feld
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      textInputAction: TextInputAction.next,
      validator: validateEmail,
    );
  }

  Widget _buildPasswordField() {
    return TextFormField(
      key: const Key('passwordField'),
      controller: _passwordController,
      obscureText: _hidePassword,
      decoration: InputDecoration(
        labelText: 'Passwort',
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _hidePassword ? 'Passwort anzeigen' : 'Passwort verbergen',
          icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
          onPressed: () => setState(() => _hidePassword = !_hidePassword),
        ),
      ),
      // „fertig“ auf der tastatur schickt direkt ab
      onFieldSubmitted: (_) => _submit(),
      validator: validatePassword,
    );
  }
}

/// symbol, app-name und begrüßung oben auf dem screen.
class _Header extends StatelessWidget {
  const _Header({required this.isRegisterMode});

  final bool isRegisterMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.casino_outlined, size: 72, color: theme.colorScheme.primary),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Board-Gamer-App',
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          isRegisterMode
              ? 'Neues Konto für die Spielgruppe anlegen'
              : 'Willkommen zurück',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// fehlertext von firebase in rot, z. b. „e-mail oder passwort ist falsch“.
class _ErrorText extends StatelessWidget {
  const _ErrorText({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      message,
      key: const Key('authError'),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.error,
      ),
      textAlign: TextAlign.center,
    );
  }
}

// -----------------------------------------------------------------------------
// prüfungen der eingaben
// - geben `null` zurück, wenn alles passt, sonst den fehlertext
// - stehen außerhalb der klasse, damit tests sie direkt aufrufen können
// -----------------------------------------------------------------------------

/// prüft das e-mail-format, nur grob: etwas, dann @, dann etwas mit punkt.
/// - genauer muss es nicht sein, firebase prüft beim absenden ohnehin
/// - regex erklärt: `[^@\s]+` = mindestens ein zeichen, das kein @ und
///   kein leerzeichen ist; `^` und `$` = vom anfang bis zum ende
String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Bitte eine E-Mail-Adresse eingeben.';
  final emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  return emailPattern.hasMatch(email)
      ? null
      : 'Bitte eine gültige E-Mail-Adresse eingeben.';
}

/// prüft die passwortlänge: firebase verlangt mindestens 6 zeichen.
/// - so sieht man den fehler sofort und nicht erst nach dem absenden
String? validatePassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return 'Bitte ein Passwort eingeben.';
  return password.length < 6
      ? 'Das Passwort braucht mindestens 6 Zeichen.'
      : null;
}
