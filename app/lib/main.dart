import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import 'ui/app.dart';

/// Web OAuth client (client_type 3 in google-services.json); Google sign-in needs it for the ID token.
const _webClientId = '658683150281-ig3du9r2seo8ua9gij9rt6rh9emj2sd6.apps.googleusercontent.com';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(); // options from android/app/google-services.json
  // Offline first: the gift table at the venue often has no signal. Writes queue and sync later.
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED);
  runApp(ProviderScope(
    overrides: [authActionsProvider.overrideWithValue(FirebaseAuthActions(serverClientId: _webClientId))],
    child: const LifafaApp(),
  ));
}
