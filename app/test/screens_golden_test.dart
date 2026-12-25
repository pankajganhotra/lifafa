import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/billing.dart';
import 'package:lifafa/data/repo.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/providers.dart';
import 'package:lifafa/ui/guests_screen.dart';
import 'package:lifafa/ui/new_event_wizard.dart';
import 'package:lifafa/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

// 390dp goldens of the new-event wizard (4 steps) and the Guests tab (free, locked 31+, unlocked), light + dark.
// Regenerate: flutter test --update-goldens test/screens_golden_test.dart (CI job "goldens" uploads them as an artifact).
Future<void> _font(String family, String file) async {
  final bytes = await File('${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter'}/bin/cache/artifacts/material_fonts/$file').readAsBytes();
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

// tvc_core's component themes name their own family, which the test engine cannot resolve (solid blocks).
// Re-state every text style that reaches a visible label with Roboto.
ThemeData _withRoboto(ThemeData t) {
  final tt = (t.brightness == Brightness.dark ? Typography.material2021().white : Typography.material2021().black)
      .apply(fontFamily: 'Roboto', displayColor: t.colorScheme.onSurface, bodyColor: t.colorScheme.onSurface);
  final label = tt.labelLarge!.copyWith(fontWeight: FontWeight.w600);
  final btn = WidgetStatePropertyAll(label);
  return t.copyWith(
    textTheme: tt,
    chipTheme: t.chipTheme.copyWith(labelStyle: tt.labelLarge, secondaryLabelStyle: tt.labelLarge),
    filledButtonTheme: FilledButtonThemeData(style: (t.filledButtonTheme.style ?? const ButtonStyle()).copyWith(textStyle: btn)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: (t.outlinedButtonTheme.style ?? const ButtonStyle()).copyWith(textStyle: btn)),
    textButtonTheme: TextButtonThemeData(style: (t.textButtonTheme.style ?? const ButtonStyle()).copyWith(textStyle: btn)),
    inputDecorationTheme: t.inputDecorationTheme.copyWith(
      hintStyle: tt.bodyLarge!.copyWith(color: t.colorScheme.onSurfaceVariant),
      labelStyle: tt.bodyLarge!.copyWith(color: t.colorScheme.onSurfaceVariant),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _font('Roboto', 'Roboto-Regular.ttf');
    await _font('Roboto', 'Roboto-Medium.ttf');
    await _font('Roboto', 'Roboto-Bold.ttf');
    // Anything without an explicit family would fall back to the test font (solid blocks); give it real glyphs.
    await _font('Ahem', 'Roboto-Regular.ttf');
    await _font('NotoSerif', 'Roboto-Regular.ttf');
    await _font('MaterialIcons', 'MaterialIcons-Regular.otf');
  });

  final themes = [('light', lifafaTheme()), ('dark', lifafaDarkTheme())];

  for (final (mode, theme) in themes) {
    Future<void> shell(WidgetTester t, FakeFirebaseFirestore db, Widget home, {bool unlocked = false}) async {
      t.view.physicalSize = const Size(1170, 2532); // 390dp at 3x
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [repoProvider.overrideWithValue(LifafaRepo(db)), unlockedProvider.overrideWith((ref) => Stream.value(unlocked))],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: _withRoboto(theme), home: home),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    testWidgets('wizard steps $mode', (t) async {
      await shell(t, FakeFirebaseFirestore(), const NewEventWizard(uid: 'u1'));
      await t.enterText(find.byType(TextField).first, 'Asha & Dev');
      for (var i = 1; i <= 4; i++) {
        await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/wizard_${i}_$mode.png'));
        if (i < 4) {
          await t.scrollUntilVisible(find.byKey(const Key('wizard-next')), 200, scrollable: find.byType(Scrollable).first);
          await t.tap(find.byKey(const Key('wizard-next')));
          await t.pumpAndSettle();
        }
      }
      // Design step again with a template selected, to show the live preview in its colours.
      await t.scrollUntilVisible(find.text('Back'), 200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.text('Back'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('wizard-design-peacock')), -200, scrollable: find.byType(Scrollable).first);
      await t.tap(find.byKey(const Key('wizard-design-peacock')));
      await t.pumpAndSettle();
      await t.drag(find.byType(Scrollable).first, const Offset(0, 2000)); // back to the top, where the live preview sits
      await t.pumpAndSettle();
      expect(find.byKey(const Key('wizard-preview')), findsOneWidget);
      await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/wizard_design_peacock_$mode.png'));
    });

    for (final (label, count, unlocked) in [('free', 12, false), ('locked', 34, false), ('unlocked', 34, true)]) {
      testWidgets('guests $label $mode', (t) async {
        final db = FakeFirebaseFirestore();
        await db.collection('events').doc('e1').collection('rsvps').get();
        for (var i = 0; i < count; i++) {
          await db.collection('events').doc('e1').collection('rsvps').add({
            'guestName': 'Guest ${i + 1}',
            'replies': {'f1': 1 + i % 3},
            'note': '',
            'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1, 0, i)),
          });
        }
        final event = LifafaEvent(
            id: 'e1', ownerUid: 'u1', shareCode: 'ABC123', type: 'wedding', coupleNames: 'Asha & Dev', functions: [EventFunction(id: 'f1', name: 'Wedding', date: '2027-02-14')]);
        await shell(t, db, Scaffold(body: GuestsScreen(event: event)), unlocked: unlocked);
        await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/guests_${label}_$mode.png'));
        if (count > 30) {
          // Scroll to the 31st household: locked shows the blurred rows + unlock button, unlocked shows the real rows.
          final pos = t.state<ScrollableState>(find.byType(Scrollable).first).position;
          for (var i = 0; i < 4; i++) {
            // The list builds lazily, so the extent grows as we reach the end.
            pos.jumpTo(pos.maxScrollExtent);
            await t.pumpAndSettle();
          }
          await t.pumpAndSettle();
          if (!unlocked) expect(find.byKey(const Key('unlock-guests')), findsOneWidget);
          await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/guests_${label}_rows31_$mode.png'));
        }
      });
    }
  }
}
