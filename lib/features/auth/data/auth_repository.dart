import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/firebase_providers.dart';
import 'auth_failure.dart';

/// (Enrico) anmelden, registrieren und abmelden.
/// - nur wer in der spielgruppe ein konto hat, sieht termine und meldungen
/// - wer sich registriert, wird automatisch mitglied der gruppe und kommt
///   in die gastgeber-reihenfolge
///
/// technisch:
/// - repository = die einzige stelle, die mit firebase auth spricht
///   -> screens kennen firebase nicht, sie rufen nur diese methoden auf
/// - firebase auth verwaltet konten (e-mail + passwort) und merkt sich die
///   anmeldung auf dem gerät, auch nach einem neustart der app
/// - fehler von firebase werden in eine [AuthFailure] mit deutschem text
///   übersetzt
class AuthRepository {
  AuthRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  /// anmeldestatus als stream: meldet jede an- und abmeldung
  /// - `null` = niemand angemeldet
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// wer gerade angemeldet ist, `null` = niemand
  User? get currentUser => _auth.currentUser;

  /// registriert ein neues mitglied.
  /// 1. konto in firebase auth anlegen (e-mail + passwort)
  /// 2. anzeigenamen am konto speichern
  /// 3. profil in firestore unter `/users/{uid}` anlegen
  ///    - adresse noch leer: die trägt man später im profil nach, sie wird
  ///      erst gebraucht, wenn man gastgeber ist
  ///    - `createdAt` mit serverzeit: zählt für die gastgeber-reihenfolge,
  ///      darum soll keine falsch gestellte handy-uhr sie verfälschen
  ///
  /// leerzeichen am rand von e-mail und name werden entfernt, z. b. vom
  /// automatischen ausfüllen der tastatur.
  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final cleanEmail = email.trim();
    final cleanName = displayName.trim();
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Registrierung fehlgeschlagen.');
      }
      await user.updateDisplayName(cleanName);
      await _firestore.collection('users').doc(user.uid).set({
        'displayName': cleanName,
        'email': cleanEmail,
        'address': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseAuthException catch (error) {
      throw AuthFailure.fromFirebase(error);
    }
  }

  /// meldet ein bestehendes mitglied an.
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AuthFailure.fromFirebase(error);
    }
  }

  /// meldet ab; die app springt dann automatisch zum login
  /// (der router beobachtet [authStateProvider]).
  Future<void> signOut() => _auth.signOut();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  ),
);

/// anmeldestatus, live.
/// - der router leitet damit zwischen login und app um
/// - screens holen sich darüber die uid des angemeldeten nutzers
final authStateProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges(),
);
