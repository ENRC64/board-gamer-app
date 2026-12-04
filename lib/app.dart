import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/notifications/status_notifications.dart';

/// (Enrico) die app als ganzes: name, aussehen, sprache und navigation.
/// - hier wird festgelegt, was für alle screens gleich ist
///
/// technisch:
/// - `MaterialApp.router` = grundbaustein jeder flutter-app im
///   material-design, hier mit go_router für die navigation
/// - welcher screen gerade zu sehen ist, entscheidet der router
///   (`app_router.dart`), nicht diese datei
class BoardGamerApp extends ConsumerWidget {
  const BoardGamerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      // name der app, z. b. in der übersicht offener apps
      title: 'Board-Gamer-App',
      // kein „debug“-band oben rechts beim entwickeln
      debugShowCheckedModeBanner: false,
      // erlaubt hinweise unten (snackbars) auch von außerhalb eines screens,
      // z. b. bei neuen statusmeldungen
      scaffoldMessengerKey: scaffoldMessengerKey,
      // farben und schriften für hell- und dunkelmodus; welcher gilt,
      // entscheidet die einstellung des handys
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: ref.watch(routerProvider),
      // alles auf deutsch: auch eingebaute texte wie „abbrechen“ im
      // kalender oder das datumsformat
      locale: const Locale('de', 'DE'),
      supportedLocales: const [Locale('de', 'DE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
