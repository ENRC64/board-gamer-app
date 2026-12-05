import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/event/presentation/event_history_screen.dart';
import '../../features/event/presentation/event_screen.dart';
import '../../features/food/presentation/food_screen.dart';
import '../../features/games/presentation/games_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../widgets/loading_indicator.dart';
import 'app_shell.dart';

/// (Enrico) navigation der app: welcher screen unter welcher adresse liegt
/// und wer wohin darf.
/// - nicht angemeldet -> immer login
/// - angemeldet -> startseite und die vier bereiche unten
/// - beim app-start, solange die anmeldung noch geprüft wird -> ladekreis
///
/// technisch:
/// - nutzt das paket go_router: jeder screen hat eine adresse (route) wie
///   `/event`, ähnlich wie bei einer webseite
/// - `redirect` wird vor jedem seitenwechsel gefragt und kann umleiten
/// - der router hört auf den anmeldestatus und leitet nach an- oder
///   abmelden von selbst um -> kein screen muss das selbst tun

/// die adressen aller screens an einer stelle.
/// - so gibt es keine tippfehler in adressen, die erst beim klicken auffallen
/// - `splash` = kurzer ladebildschirm beim start
abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const event = '/event';
  static const eventHistory = '/event/history';
  static const games = '/games';
  static const food = '/food';
  static const profile = '/profile';
}

/// wohin soll die app umleiten? `null` = bleiben, wo man ist.
///
/// | lage                          | ziel                         |
/// |-------------------------------|------------------------------|
/// | anmeldung wird noch geprüft   | splash                       |
/// | nicht angemeldet              | login                        |
/// | angemeldet, auf login/splash  | startseite (termin)          |
/// | angemeldet, sonst             | bleiben                      |
///
/// - steht als eigene funktion außerhalb des routers, damit tests alle
///   fälle ohne app prüfen können
/// - die prüfung auf `onAuthPage` wird nur im letzten fall gebraucht
String? authRedirect({
  required bool isLoading,
  required bool isLoggedIn,
  required String location,
}) {
  if (isLoading) return location == AppRoutes.splash ? null : AppRoutes.splash;
  final onAuthPage =
      location == AppRoutes.login || location == AppRoutes.splash;
  if (!isLoggedIn) return location == AppRoutes.login ? null : AppRoutes.login;
  return onAuthPage ? AppRoutes.event : null;
}

/// der router der app, als provider, damit er den anmeldestatus lesen kann.
final routerProvider = Provider<GoRouter>((ref) {
  // „klingel“ für den router: bei jeder an- oder abmeldung wird der zähler
  // erhöht, der router merkt die änderung und fragt `redirect` neu
  // - go_router kann nicht direkt auf riverpod hören, darum der umweg über
  //   einen `ValueNotifier`
  // - `onDispose`: aufräumen, wenn der provider nicht mehr gebraucht wird
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      return authRedirect(
        // „lädt“ nur, solange noch nie ein ergebnis da war; später kurz
        // nachladen soll nicht wieder den splash zeigen
        isLoading: auth.isLoading && !auth.hasValue,
        isLoggedIn: auth.value != null,
        location: state.matchedLocation,
      );
    },
    routes: [
      // ladebildschirm beim start und login: ohne leiste unten
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, _) => const Scaffold(body: LoadingIndicator()),
      ),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),

      // die vier bereiche mit leiste unten (siehe `app_shell.dart`)
      // - `indexedStack`: alle bereiche bleiben im hintergrund erhalten
      //   -> beim zurückwechseln ist alles noch so wie vorher (z. b. die
      //      scroll-position)
      // - jeder `StatefulShellBranch` ist ein bereich mit eigenem verlauf;
      //   die reihenfolge entspricht der leiste unten
      // - `(_, _)` = parameter, die hier nicht gebraucht werden
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.event,
                builder: (_, _) => const EventScreen(),
                routes: [
                  GoRoute(
                    path: 'history',
                    builder: (_, _) => const EventHistoryScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.games,
                builder: (_, _) => const GamesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.food,
                builder: (_, _) => const FoodScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
