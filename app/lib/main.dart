import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import 'ui/app.dart';

Future<void> main() async {
  // Offline-first Firestore: the gift table at the venue often has no signal. Writes queue and sync later.
  await bootstrapFirebase(appCheck: false);
  runApp(const ProviderScope(child: LifafaApp()));
}
