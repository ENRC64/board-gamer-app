import 'firestore_converters.dart';

/// (Enrico) ein spieltermin und sein zustand, so wie die app ihn kennt.
/// - ein termin = ein spieleabend bei einem mitglied zu hause
/// - enthält alles, was die app zum abend anzeigt und prüft: wann, wo, wer
///   lädt ein, in welchem zustand, und die fristen der abstimmungen
///
/// technisch:
/// - ein model = eine reine datenklasse, ohne firestore-zugriff und ohne
///   logik für die oberfläche
/// - firestore speichert dokumente als `Map` (schlüssel -> wert)
///   -> [EventModel.fromMap] baut daraus ein objekt, [toMap] den rückweg
/// - alle felder sind `final`: ein termin wird nie verändert, sondern bei
///   bedarf als neue kopie erzeugt ([copyWith])
///   -> kein teil der app kann einem anderen heimlich daten ändern

/// Lebenszyklus eines Spieltermins (A-06), einschließlich geplanter Absage.
enum EventStatus {
  planned,
  active,
  completed,
  cancelled;

  /// liest den zustand aus dem text in firestore (z. b. `'active'`).
  /// - unbekannter oder fehlender text -> `planned`
  ///   -> ein kaputter datensatz lässt die app nicht abstürzen
  static EventStatus fromName(String? name) => EventStatus.values.firstWhere(
    (status) => status.name == name,
    orElse: () => EventStatus.planned,
  );

  /// Erlaubt sind geplant → laufend/abgesagt und laufend → abgeschlossen.
  bool canTransitionTo(EventStatus next) {
    switch (this) {
      case EventStatus.planned:
        return next == EventStatus.active || next == EventStatus.cancelled;
      case EventStatus.active:
        return next == EventStatus.completed;
      case EventStatus.completed:
      case EventStatus.cancelled:
        return false;
    }
  }
}

/// ein spieltermin, gespeichert in firestore unter `/events/{id}`.
class EventModel {
  const EventModel({
    required this.id,
    required this.date,
    required this.hostId,
    required this.hostName,
    required this.address,
    this.status = EventStatus.planned,
    this.createdAt,
    this.votingDeadline,
    this.foodVotingDeadline,
    this.selectedFoodCategory,
  });

  // --- pflichtangaben: hat jeder termin ---

  /// id des firestore-dokuments
  final String id;

  /// wann der abend beginnt (datum und uhrzeit)
  final DateTime date;

  /// uid und anzeigename des gastgebers
  /// - der name wird mitgespeichert, damit die startseite ihn ohne extra
  ///   abfrage im profil anzeigen kann
  final String hostId;
  final String hostName;

  /// adresse des gastgebers, kopiert beim anlegen des termins
  /// - kopie statt verweis aufs profil: zieht der gastgeber später um,
  ///   stimmt die adresse vergangener termine trotzdem noch
  final String address;

  final EventStatus status;

  // --- optionale angaben: `?` heißt, der wert kann fehlen (`null`) ---

  /// wann der termin angelegt wurde
  final DateTime? createdAt;

  /// ende der abstimmung über die spiele
  final DateTime? votingDeadline;

  /// Ob das Spiele-Voting zum angegebenen Zeitpunkt noch offen ist.
  bool isVotingOpenAt(DateTime now) =>
      votingDeadline == null || now.isBefore(votingDeadline!);

  /// Frist der Essensabstimmung (A-13, US-07, US-08). Standard: 48 h vor
  /// dem Termin. Die Erinnerung (A-14) liegt 24 h davor und wird daraus
  /// berechnet, nicht gespeichert.
  /// ende der abstimmung über die essensrichtung
  /// - normalerweise 48 h vor dem termin
  /// - die erinnerung 24 h davor wird daraus berechnet, nicht gespeichert
  ///   -> verschiebt sich die frist, stimmt die erinnerung automatisch mit
  final DateTime? foodVotingDeadline;

  /// gewählte essensrichtung, steht erst nach der frist fest
  final String? selectedFoodCategory;

  /// ersatzdatum, falls in firestore gar kein datum steht.
  /// - 1.1.1970 (zeitpunkt 0): sollte nie vorkommen, aber die app stürzt
  ///   dann nicht ab, und der termin fällt durch das alte datum auf
  static final _missingDate = DateTime.fromMillisecondsSinceEpoch(0);

  /// baut einen termin aus einem firestore-dokument.
  /// - fehlende texte werden zu `''`, fehlende daten zu `null`
  ///   -> alte oder unvollständige dokumente führen nicht zum absturz
  factory EventModel.fromMap(String id, Map<String, dynamic> map) {
    // liest einen text; fehlt er oder ist er kein text -> leerer text
    String textOf(String key) => map[key] as String? ?? '';

    return EventModel(
      id: id,
      date: dateFromFirestore(map['date']) ?? _missingDate,
      hostId: textOf('hostId'),
      hostName: textOf('hostName'),
      address: textOf('address'),
      status: EventStatus.fromName(map['status'] as String?),
      createdAt: dateFromFirestore(map['createdAt']),
      votingDeadline: dateFromFirestore(map['votingDeadline']),
      foodVotingDeadline: dateFromFirestore(map['foodVotingDeadline']),
      selectedFoodCategory: map['selectedFoodCategory'] as String?,
    );
  }

  /// wandelt den termin in eine `Map` zum speichern in firestore.
  /// - die id steht nicht drin, sie ist der name des dokuments
  /// - `if (... != null)` in der map: das feld wird nur geschrieben, wenn
  ///   es einen wert hat -> keine leeren felder im dokument
  Map<String, dynamic> toMap() {
    return {
      'date': dateToFirestore(date),
      'hostId': hostId,
      'hostName': hostName,
      'address': address,
      'status': status.name,
      if (createdAt != null) 'createdAt': dateToFirestore(createdAt),
      if (votingDeadline != null)
        'votingDeadline': dateToFirestore(votingDeadline),
      if (foodVotingDeadline != null)
        'foodVotingDeadline': dateToFirestore(foodVotingDeadline),
      if (selectedFoodCategory != null)
        'selectedFoodCategory': selectedFoodCategory,
    };
  }

  /// kopie des termins, in der nur die angegebenen felder anders sind.
  /// - beispiel: `event.copyWith(status: EventStatus.completed)`
  /// - `??` heißt: neuer wert, falls angegeben, sonst der alte
  /// - grenze: ein feld lässt sich so nicht auf `null` zurücksetzen
  EventModel copyWith({
    DateTime? date,
    String? hostId,
    String? hostName,
    String? address,
    EventStatus? status,
    DateTime? createdAt,
    DateTime? votingDeadline,
    DateTime? foodVotingDeadline,
    String? selectedFoodCategory,
  }) {
    return EventModel(
      id: id,
      date: date ?? this.date,
      hostId: hostId ?? this.hostId,
      hostName: hostName ?? this.hostName,
      address: address ?? this.address,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      votingDeadline: votingDeadline ?? this.votingDeadline,
      foodVotingDeadline: foodVotingDeadline ?? this.foodVotingDeadline,
      selectedFoodCategory: selectedFoodCategory ?? this.selectedFoodCategory,
    );
  }

  // gleichheit: zwei termine sind gleich, wenn alle felder gleich sind
  // - ohne das wären zwei objekte mit denselben daten trotzdem „verschieden“
  //   (dart vergleicht sonst nur, ob es dasselbe objekt im speicher ist)
  // - wichtig für tests (`expect(a, b)`) und für riverpod, das nur bei
  //   echten änderungen neu zeichnet
  // - `hashCode` muss zu `==` passen: gleiche objekte -> gleicher hashcode

  @override
  bool operator ==(Object other) =>
      other is EventModel &&
      other.id == id &&
      other.date == date &&
      other.hostId == hostId &&
      other.hostName == hostName &&
      other.address == address &&
      other.status == status &&
      other.createdAt == createdAt &&
      other.votingDeadline == votingDeadline &&
      other.foodVotingDeadline == foodVotingDeadline &&
      other.selectedFoodCategory == selectedFoodCategory;

  @override
  int get hashCode => Object.hash(
    id,
    date,
    hostId,
    hostName,
    address,
    status,
    createdAt,
    votingDeadline,
    foodVotingDeadline,
    selectedFoodCategory,
  );
}
