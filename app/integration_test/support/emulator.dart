import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:lifafa/data/repo.dart';
import 'package:lifafa/ui/app.dart';
import 'package:lifafa/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tvc_core/tvc_core.dart';

/// Runs against the Firebase emulators from `firebase.e2e.json` (project demo-lifafa). Never production.
const _demoProjectId = 'demo-lifafa';
const _firestorePort = 8186;
const _authPort = 9199;
const _onboardingSeenKey = 'tvc_onboarding_seen_v1';

/// Emulator Auth accepts an unsigned Google ID token, so "Continue with Google" signs in with a fake
/// account named by [googleAccount]. Everything after the credential is the real Firebase Auth path.
class EmulatorGoogle implements AuthActions {
  static String googleAccount = 'owner';

  @override
  Future<void> signInWithGoogle() => signInAs(googleAccount);

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<void> deleteUser() async => FirebaseAuth.instance.currentUser?.delete();
}

String _b64(Map<String, Object> json) => base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');

Future<String> signInAs(String account) async {
  final idToken = '${_b64({'alg': 'none', 'typ': 'JWT'})}.${_b64({
        'sub': account,
        'email': '$account@example.test',
        'email_verified': true,
        'name': account,
      })}.';
  final cred = await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
  return cred.user!.uid;
}

/// The Auth uid for [account], signed out again. Needed before seeding data that names another user.
Future<String> uidOf(String account) async {
  await FirebaseAuth.instance.signOut();
  final uid = await signInAs(account);
  await FirebaseAuth.instance.signOut();
  return uid;
}

/// Project id of the app the tests talk to. On Android the native default app already exists (from google-services.json).
String get projectId => Firebase.app().options.projectId;

var _emulatorsWired = false;

Future<void> setUpEmulators() async {
  SharedPreferences.setMockInitialValues({_onboardingSeenKey: true});
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: '1:1234567890:web:e2e',
        messagingSenderId: '1234567890',
        projectId: _demoProjectId,
      ),
    );
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') rethrow;
  }
  if (_emulatorsWired) return;
  _emulatorsWired = true;
  FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', _firestorePort);
  await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', _authPort);
}

/// Wipes every emulator document and account so each test starts empty.
Future<void> resetEmulators() async {
  await FirebaseAuth.instance.signOut();
  for (var attempt = 1;; attempt++) {
    final client = http.Client();
    try {
      final fs = await client.delete(Uri.parse(
          'http://127.0.0.1:$_firestorePort/emulator/v1/projects/$projectId/databases/(default)/documents'));
      final auth = await client.delete(Uri.parse('http://127.0.0.1:$_authPort/emulator/v1/projects/$projectId/accounts'));
      if (fs.statusCode == 200 && auth.statusCode == 200) return;
      if (attempt == 5) throw StateError('emulator reset failed: firestore ${fs.statusCode}, auth ${auth.statusCode}');
    } finally {
      client.close();
    }
    await Future<void>.delayed(const Duration(seconds: 1));
  }
}

void phoneViewport(WidgetTester t) {
  t.view.physicalSize = const Size(824, 1830);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
}

Future<void> pumpApp(WidgetTester t) async {
  phoneViewport(t);
  await t.pumpWidget(ProviderScope(
    overrides: [authActionsProvider.overrideWithValue(EmulatorGoogle())],
    child: const LifafaApp(),
  ));
  await waitFor(t, find.text('Continue with Google'));
}

/// Pumps a single screen under the same providers the app uses (for screens reached by a co-host or stranger,
/// who have no home-screen route to them yet).
Future<void> pumpScreen(WidgetTester t, Widget screen) async {
  phoneViewport(t);
  await t.pumpWidget(ProviderScope(
    overrides: [authActionsProvider.overrideWithValue(EmulatorGoogle())],
    child: MaterialApp(theme: lifafaTheme(), home: screen),
  ));
  await t.pump();
}

/// Polls the UI until [finder] matches, or fails with [what] after [timeout]. Real async work (emulator
/// round trips) happens between frames, so pumpAndSettle is not used.
Future<void> waitFor(WidgetTester t, Finder finder, {String? what, Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
    if (DateTime.now().isAfter(end)) throw TestFailure('timed out waiting for ${what ?? finder}');
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<void> waitGone(WidgetTester t, Finder finder, {String? what, Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isEmpty) return;
    if (DateTime.now().isAfter(end)) throw TestFailure('still visible: ${what ?? finder}');
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

/// Lets queued emulator writes and listeners finish, then pumps the frames they cause.
Future<void> idle(WidgetTester t, [Duration d = const Duration(milliseconds: 800)]) async {
  await Future<void>.delayed(d);
  await t.pump(const Duration(milliseconds: 100));
}

/// The repo as the currently signed-in user, for seeding data the way the app would write it.
LifafaRepo repoAsSignedIn() => LifafaRepo(FirebaseFirestore.instance);

Future<Map<String, dynamic>?> docData(String path) async {
  final snap = await FirebaseFirestore.instance.doc(path).get();
  return snap.data();
}

String get _restBase => 'http://127.0.0.1:$_firestorePort/v1/projects/$projectId/databases/(default)/documents';

/// Reads a document as the emulator admin (rules bypassed), to check what a write really left behind.
Future<Map<String, dynamic>?> adminDoc(String path) async {
  final client = http.Client();
  try {
    final res = await client.get(Uri.parse('$_restBase/$path'), headers: {'Authorization': 'Bearer owner'});
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) throw StateError('admin read $path: ${res.statusCode}');
    final fields = (jsonDecode(res.body) as Map<String, dynamic>)['fields'] as Map<String, dynamic>? ?? const {};
    return {for (final e in fields.entries) e.key: _fromRest(e.value as Map<String, dynamic>)};
  } finally {
    client.close();
  }
}

/// Every document directly under a collection, read as the emulator admin.
Future<List<Map<String, dynamic>>> adminCollection(String collectionPath) async {
  final client = http.Client();
  try {
    final res = await client.get(Uri.parse('$_restBase/$collectionPath'), headers: {'Authorization': 'Bearer owner'});
    if (res.statusCode != 200) throw StateError('admin list $collectionPath: ${res.statusCode}');
    final docs = (jsonDecode(res.body) as Map<String, dynamic>)['documents'] as List? ?? const [];
    return [
      for (final d in docs)
        {
          'id': ((d as Map<String, dynamic>)['name'] as String).split('/').last,
          ...{for (final e in (d['fields'] as Map<String, dynamic>? ?? const {}).entries) e.key: _fromRest(e.value as Map<String, dynamic>)},
        },
    ];
  } finally {
    client.close();
  }
}

Future<int> adminCount(String collectionPath) async => (await adminCollection(collectionPath)).length;

Future<bool> accountExists(String uid) async {
  final client = http.Client();
  try {
    final res = await client.get(Uri.parse('http://127.0.0.1:$_authPort/emulator/v1/projects/$projectId/accounts'));
    final users = (jsonDecode(res.body) as Map<String, dynamic>)['users'] as List? ?? const [];
    return users.any((u) => (u as Map<String, dynamic>)['localId'] == uid);
  } finally {
    client.close();
  }
}

dynamic _fromRest(Map<String, dynamic> v) {
  if (v.containsKey('stringValue')) return v['stringValue'];
  if (v.containsKey('integerValue')) return int.parse(v['integerValue'] as String);
  if (v.containsKey('doubleValue')) return v['doubleValue'];
  if (v.containsKey('booleanValue')) return v['booleanValue'];
  if (v.containsKey('nullValue')) return null;
  if (v.containsKey('arrayValue')) {
    final values = (v['arrayValue'] as Map<String, dynamic>)['values'] as List? ?? const [];
    return [for (final x in values) _fromRest(x as Map<String, dynamic>)];
  }
  if (v.containsKey('mapValue')) {
    final fields = (v['mapValue'] as Map<String, dynamic>)['fields'] as Map<String, dynamic>? ?? const {};
    return {for (final e in fields.entries) e.key: _fromRest(e.value as Map<String, dynamic>)};
  }
  return v['timestampValue'] ?? v;
}

/// Retries [read] until it is non-null: the app writes some things without awaiting them.
Future<T> eventually<T>(Future<T?> Function() read, {String what = 'value', Duration timeout = const Duration(seconds: 15)}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    final v = await read();
    if (v != null) return v;
    if (DateTime.now().isAfter(end)) throw TestFailure('timed out waiting for $what');
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

Future<void> openFirst(WidgetTester t, String text) async {
  await t.tap(find.text(text).first);
  await waitFor(t, find.byType(NavigationBar));
  await idle(t);
}

/// Scrolls the page's list until [f] is built and fully on screen, then taps it.
Future<void> scrollToAndTap(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(f);
  await idle(t, const Duration(milliseconds: 300));
  await t.tap(f);
}

Future<void> goTab(WidgetTester t, String label) async {
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
  await idle(t, const Duration(milliseconds: 400));
}

/// Signs in through the real "Continue with Google" button and waits for the home screen.
Future<void> signInThroughUi(WidgetTester t) async {
  await pumpApp(t);
  await t.tap(find.text('Continue with Google'));
  await waitFor(t, find.text('Your celebrations'));
}

Future<void> signInAndOpen(WidgetTester t, String title) async {
  await signInThroughUi(t);
  await waitFor(t, find.text(title));
  await openFirst(t, title);
}

Finder textFieldLabelled(String label) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);

Future<void> typeInto(WidgetTester t, String label, String text) async {
  final field = textFieldLabelled(label);
  await waitFor(t, find.descendant(of: field, matching: find.byType(EditableText)));
  await t.enterText(field, text);
  await t.pump();
}

/// Runs [op] and checks it failed with Firestore's permission-denied.
Future<void> expectDenied(Future<dynamic> Function() op) async {
  Object? error;
  try {
    await op();
  } catch (e) {
    error = e;
  }
  expect(error, isA<FirebaseException>().having((e) => e.code, 'code', 'permission-denied'));
}
