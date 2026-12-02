import 'package:flutter_riverpod/flutter_riverpod.dart';

/// (Enrico) eine uhr für die app, die regelmäßig weitertickt.
/// - der countdown („in 2 stunden und 5 minuten“) und der verlauf
///   („vor 5 min.“) sollen sich von selbst aktualisieren, ohne dass man den
///   screen neu öffnet
///
/// technisch:
/// - ein stream, der „jetzt“ liefert: einmal sofort, danach alle 30 sekunden
/// - screens, die diesen provider mit `ref.watch` beobachten, werden bei
///   jedem neuen wert neu gezeichnet -> die anzeige rechnet mit der neuen
///   uhrzeit
/// - in tests wird der provider durch eine feste uhrzeit ersetzt
///   -> „in 3 tagen“ bleibt dort immer „in 3 tagen“, egal wann der test läuft
final clockProvider = StreamProvider<DateTime>((ref) async* {
  // `async*` = funktion, die nach und nach mehrere werte liefert (stream)
  // - `yield` gibt einen einzelnen wert heraus
  // - `yield*` reicht alle werte eines anderen streams weiter

  // sofort einen wert, damit der screen nicht 30 sekunden warten muss
  yield DateTime.now();

  // danach alle 30 sekunden die neue uhrzeit
  yield* Stream.periodic(_tickInterval, (_) => DateTime.now());
});

/// wie oft die uhr weitertickt.
/// - die anzeigen sind minutengenau, darum reicht eine halbe minute
///   -> die anzeige hinkt höchstens 30 sekunden hinterher
/// - öfter (z. b. jede sekunde) würde die screens unnötig oft neu zeichnen
///   und akku kosten
const _tickInterval = Duration(seconds: 30);
