// Play Store screenshots, rendered from the real screens with a sample wedding.
// Run: flutter test store_screenshots   → store_screenshots/out/*.png (1080x1920)
// Lives outside test/ so the normal `flutter test` run skips it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/data/repo.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/providers.dart';
import 'package:lifafa/ui/event_screen.dart';
import 'package:lifafa/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

Future<void> loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter';
  final material = '$root/bin/cache/artifacts/material_fonts';
  Future<void> family(String name, List<String> paths) async {
    final l = FontLoader(name);
    for (final p in paths) {
      l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await l.load();
  }

  await family('Roboto', ['$material/Roboto-Regular.ttf', '$material/Roboto-Medium.ttf', '$material/Roboto-Bold.ttf']);
  await family('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
  // Android maps 'serif' (the theme's headline font) to Noto Serif.
  await family('serif', ['/usr/share/fonts/truetype/noto/NotoSerif-Regular.ttf', '/usr/share/fonts/truetype/noto/NotoSerif-Bold.ttf']);
}

final shotKey = GlobalKey();

void main() {
  late FakeFirebaseFirestore db;
  late LifafaRepo repo;
  late String id;

  setUpAll(loadFonts);

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = LifafaRepo(db);
    id = await repo.createEvent(uid: 'u1', type: 'wedding');
    await repo.updateEvent(id, {
      'coupleNames': 'Aisha & Kabir',
      'title': 'Aisha & Kabir’s wedding',
      'date': '2027-02-14',
      'vpa': 'aisha.kabir@okaxis',
      'payeeName': 'Aisha Khan',
      'upiTested': true,
    });
    await repo.saveGoals(id, [
      Goal(id: '', title: 'Honeymoon in Bali', icon: 'plane', order: 0, targetPaise: 15000000),
      Goal(id: '', title: 'First home down payment', icon: 'home', order: 1, targetPaise: 30000000),
      Goal(id: '', title: 'Sofa for the new flat', icon: 'gift', order: 2, targetPaise: 4000000),
    ]);
    final goals = await repo.goals(id).first;
    final now = DateTime(2027, 2, 14, 21);
    var n = 0;
    for (final (name, ch, amt, g) in [
      ('Rohit Sharma', 'upi', 1100, 0),
      ('Mehta family', 'upi', 5100, 1),
      ('Priya Nair', 'upi', 2100, 0),
      ('Sunita Bua', 'cash', 11000, 1),
      ('Ankit & Riya', 'upi', 3100, 2),
      ('Dev Malhotra', 'gift', 0, -1),
      ('Kapoor uncle', 'cash', 2100, 0),
      ('Neha & Arjun', 'upi', 21000, 0),
      ('Office team', 'upi', 31000, 1),
      ('Nani', 'cash', 51000, 1),
      ('Karan Joshi', 'upi', 11000, 2),
      ('Fatima Aunty', 'upi', 25000, 0),
      ('Vikram Chacha', 'cash', 15000, 2),
    ]) {
      await repo.addEntry(id, Contribution(id: '', guestName: name, channel: ch, amountPaise: amt * 100,
          goalId: g < 0 ? null : goals[g].id, note: ch == 'gift' ? 'Dinner set' : '', receivedAt: now.subtract(Duration(minutes: 9 * n++))));
    }
    await repo.setStatus(id, 'live');
  });

  Future<void> shoot(WidgetTester t, String name, {String? tab}) async {
    t.view.physicalSize = const Size(1080, 1920);
    debugDisableShadows = false; // tests draw shadows as solid black outlines by default
    addTearDown(() => debugDisableShadows = true);
    t.view.devicePixelRatio = 2.625;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [repoProvider.overrideWithValue(repo), uidProvider.overrideWith((ref) => Stream.value('u1'))],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // The theme's button style names no font; phones fall back to Roboto, the test renderer doesn't.
        theme: lifafaTheme().copyWith(
          filledButtonTheme: FilledButtonThemeData(
            style: lifafaTheme().filledButtonTheme.style!.copyWith(
                textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Roboto', fontSize: 16, fontWeight: FontWeight.w600))),
          ),
        ),
        home: RepaintBoundary(key: shotKey, child: EventScreen(eventId: id)),
      ),
    ));
    await t.pumpAndSettle();
    if (tab != null) {
      await t.tap(find.text(tab).last);
      await t.pumpAndSettle();
    }
    final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: t.view.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('store_screenshots/out/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('01 wishlist', (t) => shoot(t, '01_wishlist'));
  testWidgets('02 register', (t) => shoot(t, '02_register', tab: 'Register'));
  testWidgets('03 share', (t) => shoot(t, '03_share', tab: 'Share'));
}
