# Board-Gamer-App

Flutter-App zur Organisation regelmäßiger Brettspielabende (Termin, Gastgeber-Rotation, Spieleabstimmung, Bewertung, Quick-Status, Essenswahl). Projektbericht im Kurs DLBCSEMSE02_D (IU).

## Technik
Flutter · Firebase (Auth, Firestore) · Riverpod · go_router

## Struktur
- `lib/` Quellcode (feature-basiert)
- `test/` Tests

## Spielvorschläge und Terminzuordnungen
- Globale Spiele liegen in `gameSuggestions`; ihre Modelldaten enthalten keine Terminzuordnungen.
- Zuordnungen liegen unter `events/{eventId}/assignedGameSuggestions/{suggestionId}`. `gameSuggestionUsage/{suggestionId}` hält den atomar gepflegten Zähler für Bearbeitungs- und Löschsperren.
- Abgesagte Termine erhalten den Status `cancelled`; Zuordnungen und Usage-Zähler bleiben als Historie erhalten.

## Setup
_wird in T-69 ergänzt_

## Branch- und Commit-Konvention
Branch `feature/<task-id>-<name>`, Commit `[T-xx] Kurzbeschreibung`, Merge nur per Pull Request mit Review.
