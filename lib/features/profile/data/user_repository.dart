import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/user_model.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../auth/data/auth_repository.dart';

/// (Enrico) profile der mitglieder lesen und ändern.
/// - das eigene profil: name und adresse anzeigen und bearbeiten
/// - alle mitglieder: für die gastgeber-reihenfolge und die anzeige, wer
///   als nächstes einlädt
///
/// technisch:
/// - repository = die einzige stelle, die mit firestore über profile spricht
/// - profile liegen unter `/users/{uid}`, die uid kommt vom login-konto
/// - lesen geschieht live (streams): ändert jemand sein profil, sehen es
///   alle sofort
class UserRepository {
  UserRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  /// ein profil, live; `null`, wenn es (noch) nicht existiert.
  Stream<UserModel?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      return data == null ? null : UserModel.fromMap(snapshot.id, data);
    });
  }

  /// alle mitglieder, live, sortiert nach registrierung (früheste zuerst).
  /// - grundlage für die gastgeber-reihenfolge
  Stream<List<UserModel>> watchAllUsers() {
    return _users
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => UserModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// speichert name und adresse.
  /// - leerzeichen am rand werden entfernt
  /// - `SetOptions(merge: true)`: nur diese felder überschreiben, andere wie
  ///   `createdAt` bleiben erhalten
  ///   -> fehlt das dokument ganz, wird es dabei angelegt (z. b. wenn bei
  ///      der registrierung das speichern des profils schiefging)
  Future<void> updateProfile({
    required String uid,
    required String email,
    required String displayName,
    required String address,
  }) {
    return _users.doc(uid).set({
      'displayName': displayName.trim(),
      'email': email,
      'address': address.trim(),
    }, SetOptions(merge: true));
  }
}

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(ref.watch(firestoreProvider)),
);

/// profil des angemeldeten nutzers, live.
/// - niemand angemeldet -> `null`
/// - wechselt die anmeldung, wird automatisch das neue profil geladen,
///   weil der provider den anmeldestatus beobachtet
final currentUserProfileProvider = StreamProvider<UserModel?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watchUser(user.uid);
});

/// alle mitglieder, live, sortiert nach registrierung.
final allUsersProvider = StreamProvider<List<UserModel>>(
  (ref) => ref.watch(userRepositoryProvider).watchAllUsers(),
);
