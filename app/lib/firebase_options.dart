// Public Firebase client config (web). Safe to commit; access is enforced by Auth and Firestore rules.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  /// Web only. On Android, Firebase reads android/app/google-services.json, so this returns null there.
  static FirebaseOptions? get currentPlatform => kIsWeb ? web : null;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCzHEJo6CK68lgB-7CI0gNWlcfT_PvnvCs',
    appId: '1:658683150281:web:e2326ae09b688c0c833218',
    messagingSenderId: '658683150281',
    projectId: 'tvc-lifafa',
    authDomain: 'tvc-lifafa.firebaseapp.com',
    storageBucket: 'tvc-lifafa.firebasestorage.app',
  );
}
