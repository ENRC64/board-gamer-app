import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// (Enrico) zugang zu firebase für die ganze app.
/// - firebase auth: konten und anmeldung
/// - firestore: die datenbank für termine, profile und meldungen
///
/// technisch:
/// - die repositories holen sich firebase nur über diese provider, nie
///   direkt über `FirebaseAuth.instance`
///   -> in tests lassen sich hier attrappen einsetzen (z. b.
///      `FakeFirebaseFirestore`), ohne die echte datenbank zu berühren
final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);
