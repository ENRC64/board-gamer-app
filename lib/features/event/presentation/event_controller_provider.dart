import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'event_controller.dart';

/// Provider für Aktionen rund um den Termin.
final eventControllerProvider = AsyncNotifierProvider<EventController, void>(
  EventController.new,
);
