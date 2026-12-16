import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/emulator.dart';
import 'support/seed.dart';

Future<List<Map<String, dynamic>>> _goalsInOrder(String eventId) async {
  final goals = await adminCollection('events/$eventId/goals');
  return goals..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('adds two goals and they are saved in order with their targets', (t) async {
    final id = await seedWishlist();
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.text('Add goals'));
    await waitFor(t, find.byKey(const Key('save-goals')));

    await t.enterText(find.byKey(const Key('goal-title-0')), 'Honeymoon in Goa');
    await t.enterText(find.byKey(const Key('goal-target-0')), '150000');
    await t.tap(find.text('Add a goal'));
    await t.pump();
    await t.enterText(find.byKey(const Key('goal-title-1')), 'First home');
    await t.enterText(find.byKey(const Key('goal-target-1')), '10,00,000');
    await t.pump();
    await t.tap(find.byKey(const Key('save-goals')));
    await waitGone(t, find.byKey(const Key('save-goals')));
    await idle(t);

    final goals = await _goalsInOrder(id);
    expect(goals.map((d) => d['title']).toList(), ['Honeymoon in Goa', 'First home']);
    expect(goals.map((d) => d['order']).toList(), [0, 1]);
    expect(goals.map((d) => d['targetPaise']).toList(), [15000000, 100000000]);
    expect(goals.map((d) => d['confirmedPaise']).toList(), [0, 0]);
    expect(find.text('Honeymoon in Goa'), findsOneWidget);
  });

  testWidgets('editing a goal keeps its id; removing one deletes it', (t) async {
    final id = await seedWishlist(goals: [(title: 'Honeymoon in Goa', rupees: 150000), (title: 'First home', rupees: 1000000)]);
    final before = {for (final d in await adminCollection('events/$id/goals')) d['title'] as String: d['id'] as String};

    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.text('Edit goals'));
    await waitFor(t, find.byKey(const Key('save-goals')));
    await t.enterText(find.byKey(const Key('goal-title-0')), 'Honeymoon in Greece');
    await t.tap(find.byTooltip('Remove').at(1));
    await t.pump();
    await t.tap(find.byKey(const Key('save-goals')));
    await waitGone(t, find.byKey(const Key('save-goals')));
    await idle(t);

    final goals = await adminCollection('events/$id/goals');
    expect(goals, hasLength(1));
    expect(goals.single['title'], 'Honeymoon in Greece');
    expect(goals.single['id'], before['Honeymoon in Goa'], reason: 'an edited goal keeps its id');
  });

  testWidgets('a target under ₹5,000 or an empty name is refused and nothing is saved', (t) async {
    final id = await seedWishlist();
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.text('Add goals'));
    await waitFor(t, find.byKey(const Key('save-goals')));
    await t.enterText(find.byKey(const Key('goal-target-0')), '100');
    await t.tap(find.byKey(const Key('save-goals')));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Goal 1 needs a name'), findsOneWidget);
    expect(find.text('Goal 1: The amount must be at least ₹5,000'), findsOneWidget);
    expect(await adminCount('events/$id/goals'), 0);
  });

  testWidgets('a wishlist holds at most six goals', (t) async {
    await seedWishlist();
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.text('Add goals'));
    await waitFor(t, find.byKey(const Key('save-goals')));
    // The editor starts with one row; keep adding until the button goes away.
    for (var i = 0; i < 6 && find.text('Add a goal').evaluate().isNotEmpty; i++) {
      await t.ensureVisible(find.text('Add a goal'));
      await t.tap(find.text('Add a goal'));
      await t.pump();
    }
    expect(find.text('Add a goal'), findsNothing);
    expect(find.byKey(const Key('goal-target-5')), findsOneWidget);
    expect(find.byKey(const Key('goal-target-6')), findsNothing);
  });
}
