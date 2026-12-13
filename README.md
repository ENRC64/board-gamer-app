# Board-Gamer-App

Mobile App zur Organisation regelmäßiger Brettspielabende einer festen Gruppe. Entstanden als Projektbericht im Kurs **DLBCSEMSE02_D** (IU Internationale Hochschule), Aufgabe 2 „Board-Gamer-App“.

Team: Enrico (E) · Roland (R)

---

## Worum es geht

Eine Spielegruppe trifft sich reihum bei einem Mitglied zu Hause. Die App nimmt der Gruppe die Abstimmung rund um diese Abende ab:

| Bereich                 | Funktion                                                                                                                            |
| ----------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| **Konto & Profil**      | Registrierung und Anmeldung per E-Mail/Passwort, Anzeigename und Adresse pflegen (die Adresse wird gebraucht, um Gastgeber zu sein) |
| **Termin**              | Nächsten Spieleabend ansetzen, ändern, starten, abschließen oder absagen; der Gastgeber wird automatisch per **Rotation** bestimmt  |
| **Quick-Status**        | Kurze Meldungen an die Gruppe („pünktlich“, „+15 min“, „fahre los“, eigener Text) statt eines vollständigen Chats                   |
| **Spiele**              | Gemeinsame Spielvorschläge sammeln, einem Termin zuordnen und darüber abstimmen                                                     |
| **Essen**               | Abstimmung über die Essensrichtung mit Frist, Zwischenstand und Ergebnis; bei Gleichstand entscheidet der Gastgeber                 |
| **Bewertung & Verlauf** | Abgeschlossene Abende bewerten, Verlauf vergangener Termine ansehen                                                                 |
| **Benachrichtigungen**  | Lokale Benachrichtigungen bei neuen Statusmeldungen und Erinnerungen an die Essensabstimmung                                        |

Die App hat vier Bereiche in der unteren Navigationsleiste: **Termin**, **Spiele**, **Essen**, **Profil**.

---

## Schnellstart

### Voraussetzungen

- Flutter **3.50.0** (stable) mit Dart **3.14**
- Android-Emulator oder Android-Gerät (ab Android 13 fragt die App beim ersten Start einmalig nach der Erlaubnis für Benachrichtigungen)
- Kein eigenes Firebase-Projekt nötig: Die Konfiguration für das Projektteam-Firebase (`board-gamer-app-uni`) liegt bereits im Repo (`lib/firebase_options.dart`, `android/app/google-services.json`).

> Hinweis: Firebase ist nur für **Android** konfiguriert. iOS, Web und Desktop werden nicht unterstützt.

### App starten

```bash
git clone https://github.com/ENRC64/board-gamer-app.git
```

```bash
cd board-gamer-app
```

```bash
flutter pub get
```

```bash
flutter run
```

Nach dem Start lässt sich über den Umschalter auf der Login-Seite direkt ein neues Konto anlegen. Um Rotation, Abstimmungen und Statusmeldungen zu sehen, empfiehlt es sich, zwei Konten auf zwei Emulatoren/Geräten zu verwenden.

### Tests und Code-Qualität

```bash
flutter test
```

```bash
flutter analyze
```

```bash
dart format --output=none --set-exit-if-changed lib test
```

Die Tests laufen ohne echte Datenbank: Firestore und Firebase Auth werden durch `fake_cloud_firestore` bzw. `firebase_auth_mocks` ersetzt, weitere Abhängigkeiten durch `mocktail`. Dieselben drei Prüfungen laufen bei jedem Pull Request und jedem Push auf `main` automatisch per GitHub Actions (`.github/workflows/ci.yml`).

---

## Technik

| Thema              | Lösung                                                                        |
| ------------------ | ----------------------------------------------------------------------------- |
| UI-Framework       | Flutter, Material 3 (zentrales Theme in `lib/core/theme/`)                    |
| Backend            | Firebase Authentication, Cloud Firestore                                      |
| Zustandsverwaltung | Riverpod (`flutter_riverpod`)                                                 |
| Navigation         | `go_router` mit Anmelde-Weiterleitung                                         |
| Benachrichtigungen | `flutter_local_notifications` + `timezone` (lokal auf dem Gerät, kein Server) |
| Tests              | `flutter_test`, `fake_cloud_firestore`, `firebase_auth_mocks`, `mocktail`     |
| Zugriffsschutz     | Firestore Security Rules (`firestore.rules`)                                  |

---

## Architektur

Der Code ist **nach Funktionen (Features)** gegliedert. Jedes Feature folgt derselben Schichtung:

```
presentation/   Screens, Widgets, Controller   ← was der Nutzer sieht
      │
      ▼
domain/         reine Regeln (ohne Firestore)  ← z. B. Gastgeber-Rotation, Abstimmungsfristen
      │
      ▼
data/           Repositories + Provider        ← einzige Stelle mit Firestore-Zugriff
      │
      ▼
Firebase (Auth, Firestore)
```

- **Repository-Pattern:** Screens kennen Firestore nicht, sie rufen nur Methoden eines Repositorys auf. Dadurch lässt sich die Datenbank in Tests durch eine Attrappe ersetzen.
- **Reine Domänenfunktionen:** Regeln wie die Gastgeber-Rotation (`host_rotation.dart`) oder Fristen der Essensabstimmung (`food_voting.dart`, `food_reminder.dart`) bekommen alle Eingaben (auch „jetzt“) als Parameter und sind dadurch ohne Datenbank und Uhr testbar.
- **Doppelte Prüfung:** Wichtige Regeln werden in der App vor dem Schreiben geprüft und zusätzlich serverseitig durch die Security Rules.
- **Einheitliche Zustände:** Jeder Screen zeigt einen Lade-, Leer- und Fehlerzustand (gemeinsame Widgets in `lib/core/widgets/`).

### Ordnerstruktur

```
lib/
├── main.dart               Startpunkt: Firebase, Datumsformat, Zeitzone, Benachrichtigungen
├── app.dart                MaterialApp mit Theme und Router
├── firebase_options.dart   automatisch erzeugte Firebase-Konfiguration
├── core/
│   ├── models/             Datenklassen (Termin, Nutzer, Stimmen, Bewertungen …)
│   ├── providers/          gemeinsame Provider (Firebase-Instanzen, Uhr)
│   ├── routing/            Routen, Anmelde-Weiterleitung, Navigationsleiste
│   ├── theme/              Material-3-Theme, Abstände
│   ├── utils/              Hilfsfunktionen (Datum, Namen)
│   └── widgets/            wiederverwendbare Widgets (Laden, Leer, Fehler …)
└── features/
    ├── auth/               Anmeldung und Registrierung
    ├── event/              Termine, Gastgeber-Rotation, Verlauf, Bewertungen
    ├── games/              Spielvorschläge, Zuordnung zum Termin, Spieleabstimmung
    ├── food/               Essensabstimmung, Frist, Erinnerungen
    ├── status/             Quick-Status
    ├── notifications/      lokale Benachrichtigungen
    └── profile/            Profilseite

test/                       spiegelt die Struktur von lib/
```

### Datenmodell (Firestore)

```
users/{uid}                                   Profil (Name, Adresse)
gameSuggestions/{suggestionId}                globale Spielvorschläge
gameSuggestionUsage/{suggestionId}            Zähler: wie oft ein Spiel einem Termin zugeordnet ist
events/{eventId}                              Spieleabend (Datum, Gastgeber, Status)
 ├── assignedGameSuggestions/{suggestionId}   dem Termin zugeordnete Spiele
 ├── gameVotes/{userId}_{suggestionId}        Spielstimmen
 ├── foodVotes/{uid}                          Essensstimme je Mitglied
 ├── statusMessages/{id}                      Quick-Status-Meldungen
 ├── ratings/{userId}                         Bewertung je Mitglied
 └── ratingSummary/{docId}                    zusammengefasste Bewertung
```

- Spielvorschläge sind terminunabhängig; die Zuordnung zu einem Termin liegt als Unterdokument beim Termin. Der Zähler in `gameSuggestionUsage` wird atomar gepflegt und sperrt das Bearbeiten oder Löschen eines bereits verwendeten Spiels.
- Abgesagte Termine erhalten den Status `cancelled`; Zuordnungen und Zähler bleiben als Historie erhalten.
- Wo die Dokument-ID die Nutzer-ID ist (`foodVotes`, `ratings`), ist doppeltes Abstimmen bzw. Bewerten technisch ausgeschlossen.

---

## Code-Dokumentation

Die Quelldateien beginnen jeweils mit einem Kopfkommentar, der erklärt, **wozu** die Datei da ist (fachlich) und **wie** sie funktioniert (technisch). Die Kommentare sind bewusst auf Einsteigerniveau gehalten. Ein guter Einstieg zum Lesen:

1. `lib/main.dart` – Start der App
2. `lib/core/routing/app_router.dart` – Navigation und Anmelde-Weiterleitung
3. `lib/features/event/domain/host_rotation.dart` – Gastgeber-Rotation als reine Funktion
4. `lib/features/event/data/event_repository.dart` – Repository-Pattern am Beispiel der Termine
5. `lib/features/event/presentation/event_screen.dart` – Startseite mit Lade-/Leer-/Fehlerzustand
