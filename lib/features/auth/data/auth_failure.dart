import 'package:firebase_auth/firebase_auth.dart';

/// (Enrico) ein fehler beim anmelden oder registrieren, mit verständlichem
/// deutschem text, z. b. „e-mail oder passwort ist falsch“.
/// - firebasee meldet fehler nur als englische codes wie `wrong-password`
/// - die sollen nutzer nie sehen, sondern einen satz, mit dem sie etwas
///   anfangen können
///
/// technisch:
/// - `implements Exception` -> lässt sich mit `throw` auslösen und abfangen
/// - das repository übersetzt jeden firebase-fehler hiermit, der login-screen
///   zeigt `toString()` unter dem formular an
/// - `toString()` liefert nur den text, ohne „Exception:“ davor
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  /// fertiger deutscher text für die anzeige
  final String message;

  /// übersetzt einen firebase-fehlercode in eine deutsche meldung.
  /// - mehrere codes mit `||` -> gleiche meldung für alle
  /// - `_` am ende = jeder andere code -> allgemeine meldung
  factory AuthFailure.fromFirebase(FirebaseAuthException error) {
    final message = switch (error.code) {
      'invalid-email' => 'Die E-Mail-Adresse ist ungültig.',
      'user-disabled' => 'Dieses Konto wurde deaktiviert.',
      // bewusst eine meldung für „e-mail unbekannt“ und „passwort falsch“
      // -> sonst könnte man ausprobieren, welche e-mails ein konto haben
      // - neuere firebase-versionen melden darum nur noch
      //   `invalid-credential` bzw. `INVALID_LOGIN_CREDENTIALS`
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'INVALID_LOGIN_CREDENTIALS' => 'E-Mail oder Passwort ist falsch.',
      'email-already-in-use' =>
        'Für diese E-Mail-Adresse gibt es bereits ein Konto.',
      'weak-password' => 'Das Passwort ist zu schwach (mindestens 6 Zeichen).',
      // firebase sperrt nach vielen fehlversuchen kurz, gegen passwort-raten
      'too-many-requests' =>
        'Zu viele Versuche. Bitte später erneut versuchen.',
      'network-request-failed' =>
        'Keine Internetverbindung. Bitte Verbindung prüfen.',
      // nur ein einrichtungsfehler im firebase-projekt, nicht beim nutzer
      'operation-not-allowed' =>
        'Anmeldung per E-Mail ist im Firebase-Projekt nicht aktiviert.',
      _ => 'Anmeldung fehlgeschlagen. Bitte erneut versuchen.',
    };
    return AuthFailure(message);
  }

  @override
  String toString() => message;
}
