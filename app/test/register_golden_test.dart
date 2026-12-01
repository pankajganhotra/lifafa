import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/data/repo.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/providers.dart';
import 'package:lifafa/ui/register_screen.dart';
import 'package:lifafa/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

// Goldens of the Register tab: light, dark, 200% text (test/goldens/register_*.png). Regenerate with
//   flutter test --update-goldens test/register_golden_test.dart
Future<void> _font(String family, String file) async {
  final bytes = await File('${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter'}/bin/cache/artifacts/material_fonts/$file').readAsBytes();
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

ThemeData _withRoboto(ThemeData t) => t.copyWith(
      textTheme: (t.brightness == Brightness.dark ? Typography.material2021().white : Typography.material2021().black)
          .apply(fontFamily: 'Roboto', displayColor: t.colorScheme.onSurface, bodyColor: t.colorScheme.onSurface),
    );

void main() {
  setUpAll(() async {
    await _font('Roboto', 'Roboto-Regular.ttf');
    await _font('NotoSerif', 'Roboto-Regular.ttf');
    await _font('MaterialIcons', 'MaterialIcons-Regular.otf');
  });

  for (final (name, theme, scale) in [('light', lifafaTheme(), 1.0), ('dark', lifafaDarkTheme(), 1.0), ('text200', lifafaTheme(), 2.0)]) {
    testWidgets('register tab $name', (t) async {
      t.view.physicalSize = const Size(1080, 3200);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final db = FakeFirebaseFirestore();
      final repo = LifafaRepo(db);
      final id = await repo.createEvent(uid: 'u1', type: 'wedding');
      await repo.saveGoals(id, [Goal(id: '', title: 'Honeymoon in Bali', icon: 'plane', targetPaise: 15000000)]);
      final goals = await repo.goals(id).first;
      final event = LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
      await repo.addEntry(id, Contribution(id: '', guestName: 'Rohit Sharma', channel: 'upi', amountPaise: 110100, goalId: goals.first.id, note: 'Congratulations!', receivedAt: DateTime(2027, 2, 14)));
      await repo.addEntry(id, Contribution(id: '', guestName: 'Meera Aunty', channel: 'cash', amountPaise: 510000, receivedAt: DateTime(2027, 2, 14)));
      await repo.addEntry(id, Contribution(id: '', guestName: 'Kapoor family', channel: 'gift', amountPaise: 0, note: 'Mixer grinder', receivedAt: DateTime(2027, 2, 14)));
      await t.pumpWidget(ProviderScope(
        overrides: [repoProvider.overrideWithValue(repo)],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(theme),
          builder: (c, w) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: w!),
          home: Scaffold(body: RegisterScreen(event: event, goals: goals)),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await expectLater(find.byType(Scaffold).first, matchesGoldenFile('goldens/register_$name.png'));
    });
  }
}
