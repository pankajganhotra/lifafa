import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/ui/components/envelope.dart';
import 'package:lifafa/ui/components/goal_card.dart';
import 'package:lifafa/ui/components/register_row.dart';
import 'package:lifafa/ui/components/share_card.dart';
import 'package:lifafa/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

// Goldens for the four components: light, dark and 200% text (test/goldens/components_*.png). Regenerate with
//   flutter test --update-goldens test/components_golden_test.dart
Future<void> _font(String family, String file) async {
  final bytes = await File(
    '${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter'}/bin/cache/artifacts/material_fonts/$file',
  ).readAsBytes();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

ThemeData _withRoboto(ThemeData t) => t.copyWith(
  textTheme: t.brightness == Brightness.dark
      ? Typography.material2021().white.apply(
          fontFamily: 'Roboto',
          displayColor: t.colorScheme.onSurface,
          bodyColor: t.colorScheme.onSurface,
        )
      : Typography.material2021().black.apply(
          fontFamily: 'Roboto',
          displayColor: t.colorScheme.onSurface,
          bodyColor: t.colorScheme.onSurface,
        ),
);

final _goals = [
  Goal(
    id: 'g1',
    title: 'Honeymoon in Bali',
    icon: 'plane',
    targetPaise: 15000000,
    confirmedPaise: 6000000,
  ),
  Goal(
    id: 'g2',
    title: 'A new sofa',
    icon: 'sofa',
    targetPaise: 4000000,
    confirmedPaise: 4000000,
  ),
];
final _entries = [
  Contribution(
    id: 'c1',
    guestName: 'Rohit Sharma',
    channel: 'upi',
    amountPaise: 110100,
    goalId: 'g1',
    note: 'Congratulations!',
    receivedAt: DateTime(2026, 11, 1),
  ),
  Contribution(
    id: 'c2',
    guestName: 'Meera Aunty',
    channel: 'gift',
    amountPaise: 0,
    note: 'Mixer grinder',
    receivedAt: DateTime(2026, 11, 1),
  ),
];

Widget _gallery() => Padding(
  padding: const EdgeInsets.all(16),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Envelope(
        title: 'Asha & Dev',
        occasion: 'Wedding',
        date: '14 Feb 2027',
        state: EnvelopeState.live,
      ),
      const SizedBox(height: 12),
      for (final g in _goals) ...[
        GoalCard(goal: g),
        const SizedBox(height: 12),
      ],
      for (final e in _entries)
        RegisterRow(
          entry: e,
          goalTitle: e.goalId == null ? null : 'Honeymoon in Bali',
        ),
      const SizedBox(height: 12),
      Center(
        child: ShareCard(
          occasion: 'Wedding',
          names: 'Asha & Dev',
          date: '14 Feb 2027',
          url: 'https://lifafa.example/abc123',
        ),
      ),
    ],
  ),
);

void main() {
  setUpAll(() async {
    await _font('Roboto', 'Roboto-Regular.ttf');
    await _font(
      'NotoSerif',
      'Roboto-Regular.ttf',
    ); // stands in for the bundled serif
    await _font('MaterialIcons', 'MaterialIcons-Regular.otf');
  });

  for (final (name, theme, scale) in [
    ('light', lifafaTheme(), 1.0),
    ('dark', lifafaDarkTheme(), 1.0),
    ('text200', lifafaTheme(), 2.0),
  ]) {
    testWidgets('components $name', (t) async {
      t.view.physicalSize = const Size(1080, 3600);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _withRoboto(theme),
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: w!,
          ),
          home: Scaffold(body: SingleChildScrollView(child: _gallery())),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull); // no overflow at 200% text
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/components_$name.png'),
      );
    });
  }

  testWidgets('goal card shows funded and in-progress', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lifafaTheme(),
        home: Scaffold(
          body: Column(children: [for (final g in _goals) GoalCard(goal: g)]),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('40%'), findsOneWidget);
    expect(find.textContaining('Fully funded'), findsOneWidget);
  });

  testWidgets('reduced motion skips the entrance animation', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: lifafaTheme(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: const Scaffold(
            body: Envelope(title: 'Asha & Dev', occasion: 'Wedding'),
          ),
        ),
      ),
    );
    expect(tester(t).first, findsOneWidget);
  });
}

Finder tester(WidgetTester t) => find.text('Asha & Dev');
