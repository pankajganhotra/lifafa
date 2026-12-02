import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import 'firebase_options.dart';
import 'ui/app.dart';

/// Web OAuth client (client_type 3 in google-services.json); Google sign-in needs it for the ID token.
const _webClientId = '658683150281-ig3du9r2seo8ua9gij9rt6rh9emj2sd6.apps.googleusercontent.com';

Future<void> main() async {
  // Offline-first Firestore: the gift table at the venue often has no signal. Writes queue and sync later.
  await bootstrapFirebase(options: DefaultFirebaseOptions.currentPlatform, appCheck: false);
  runApp(ProviderScope(
    overrides: [authActionsProvider.overrideWithValue(FirebaseAuthActions(serverClientId: _webClientId))],
    child: const LifafaApp(),
  ));
}
