import 'firestore_converters.dart';

/// (Enrico) ein mitglied der spielgruppe mit seinem profil.
/// - name: so sehen die anderen einen in der app
/// - adresse: wird gebraucht, sobald man gastgeber ist, denn der abend
///   findet bei einem zu hause statt
/// - registrierungsdatum: entscheidet bei gleichstand in der
///   gastgeber-reihenfolge
///
/// technisch:
/// - model = reine datenklasse ohne firestore-zugriff
/// - gespeichert unter `/users/{uid}`; die uid kommt vom login-konto
///   (firebase auth), dadurch gehören konto und profil fest zusammen
/// - [UserModel.fromMap] baut das objekt aus einem firestore-dokument,
///   [toMap] den rückweg
class UserModel {
  const UserModel({
    required this.uid,
    required this.displayName,
    required this.email,
    this.address = '',
    this.createdAt,
  });

  final String uid;
  final String displayName;
  final String email;

  /// wohnadresse, darf anfangs leer sein
  /// - pflicht erst, wenn man als gastgeber einen termin ansetzen will
  final String address;

  /// wann sich das mitglied registriert hat
  /// - bei gleichstand in der gastgeber-reihenfolge kommt zuerst dran, wer
  ///   länger dabei ist
  final DateTime? createdAt;

  /// hat das mitglied eine adresse eingetragen? nur leerzeichen zählen nicht.
  bool get hasAddress => address.trim().isNotEmpty;

  /// baut ein profil aus einem firestore-dokument.
  /// - fehlende texte werden zu `''` -> kein absturz bei alten dokumenten
  factory UserModel.fromMap(String uid, Map<String, dynamic> map) {
    // liest einen text; fehlt er oder ist er kein text -> leerer text
    String textOf(String key) => map[key] as String? ?? '';

    return UserModel(
      uid: uid,
      displayName: textOf('displayName'),
      email: textOf('email'),
      address: textOf('address'),
      createdAt: dateFromFirestore(map['createdAt']),
    );
  }

  /// wandelt das profil in eine `Map` zum speichern in firestore.
  /// - ohne `uid`, die ist der name des dokuments
  /// - `createdAt` nur, wenn es einen wert hat
  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'email': email,
      'address': address,
      if (createdAt != null) 'createdAt': dateToFirestore(createdAt),
    };
  }

  /// kopie, in der nur die angegebenen felder anders sind.
  /// - beispiel: `user.copyWith(address: 'neue str. 2')`
  /// - `??` heißt: neuer wert, falls angegeben, sonst der alte
  UserModel copyWith({
    String? displayName,
    String? email,
    String? address,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      address: address ?? this.address,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  // gleichheit: zwei profile sind gleich, wenn alle felder gleich sind
  // - sonst vergleicht dart nur, ob es dasselbe objekt im speicher ist
  // - `hashCode` muss zu `==` passen: gleiche objekte -> gleicher hashcode

  @override
  bool operator ==(Object other) =>
      other is UserModel &&
      other.uid == uid &&
      other.displayName == displayName &&
      other.email == email &&
      other.address == address &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(uid, displayName, email, address, createdAt);
}
