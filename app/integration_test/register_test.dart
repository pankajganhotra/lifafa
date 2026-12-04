import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/emulator.dart';
import 'support/seed.dart';

Finder _segment(String label) => find.descendant(of: find.byType(SegmentedButton<String>), matching: find.text(label));

String _total(WidgetTester t) => t.widget<Text>(find.byKey(const Key('register-total'))).data!;

Future<void> _addEntry(WidgetTester t, {required String name, String? channel, String? amount}) async {
  await t.tap(find.byKey(const Key('add-entry')));
  await waitFor(t, find.byKey(const Key('entry-name')));
  if (channel != null) {
    await t.tap(_segment(channel));
    await t.pump();
  }
  await t.enterText(find.byKey(const Key('entry-name')), name);
  if (amount != null) await t.enterText(find.byKey(const Key('entry-amount')), amount);
  await t.pump();
  await t.tap(find.byKey(const Key('entry-save')));
  await waitGone(t, find.byKey(const Key('entry-save')));
  await idle(t);
}

Future<Map<String, dynamic>> _onlyGoal(String eventId) async => (await adminCollection('events/$eventId/goals')).single;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('UPI, cash and gift entries: totals and the goal total follow the register', (t) async {
    final id = await seedWishlist(goals: [(title: 'Honeymoon', rupees: 150000)]);
    await signInAndOpen(t, 'Aisha & Kabir');
    await goTab(t, 'Register');
    expect(find.text('No shagun yet'), findsOneWidget);

    await _addEntry(t, name: 'Rohit Sharma', amount: '1100');
    expect(_total(t), '₹1,100');

    await _addEntry(t, name: 'Meera Iyer', channel: 'Cash', amount: '501.50');
    expect(_total(t), '₹1,601.50');

    await _addEntry(t, name: 'Aunt Sunita', channel: 'Gift');
    expect(_total(t), '₹1,601.50', reason: 'a gift may have no value');
    expect(find.text('3 entries'), findsOneWidget);

    final goal = await eventually(() async {
      final g = await _onlyGoal(id);
      return g['confirmedPaise'] == 160150 ? g : null;
    }, what: 'goal confirmedPaise 160150');
    expect(goal['title'], 'Honeymoon');
  });

  testWidgets('editing an entry changes the register total and the goal total', (t) async {
    final id = await seedWishlist(
      goals: [(title: 'Honeymoon', rupees: 150000)],
      entries: [(name: 'Rohit Sharma', rupees: 1100, channel: 'upi', goalTitle: 'Honeymoon')],
    );
    await signInAndOpen(t, 'Aisha & Kabir');
    await goTab(t, 'Register');
    await t.tap(find.text('Rohit Sharma'));
    await waitFor(t, find.byKey(const Key('entry-amount')));
    await t.enterText(find.byKey(const Key('entry-amount')), '2000');
    await t.pump();
    await t.tap(find.byKey(const Key('entry-save')));
    await waitGone(t, find.byKey(const Key('entry-save')));
    await idle(t);

    expect(_total(t), '₹2,000');
    await eventually(() async => (await _onlyGoal(id))['confirmedPaise'] == 200000 ? true : null,
        what: 'goal confirmedPaise 200000');
  });

  testWidgets('swiping an entry away updates the goal total, and Undo brings it back', (t) async {
    final id = await seedWishlist(
      goals: [(title: 'Honeymoon', rupees: 150000)],
      entries: [(name: 'Rohit Sharma', rupees: 1100, channel: 'upi', goalTitle: 'Honeymoon')],
    );
    await signInAndOpen(t, 'Aisha & Kabir');
    await goTab(t, 'Register');

    await t.drag(find.text('Rohit Sharma'), const Offset(-600, 0));
    await waitFor(t, find.text('Removed Rohit Sharma'));
    await eventually(() async => await adminCount('events/$id/contributions') == 0 ? true : null, what: 'entry deleted');
    await eventually(() async => (await _onlyGoal(id))['confirmedPaise'] == 0 ? true : null, what: 'goal back to 0');

    await t.tap(find.text('Undo'));
    await idle(t);
    await eventually(() async => await adminCount('events/$id/contributions') == 1 ? true : null, what: 'entry restored');
    await eventually(() async => (await _onlyGoal(id))['confirmedPaise'] == 110000 ? true : null,
        what: 'goal back to ₹1,100');
  });

  testWidgets('search narrows the register by guest name', (t) async {
    await seedWishlist(entries: [
      (name: 'Rohit Sharma', rupees: 1100, channel: 'upi', goalTitle: null),
      (name: 'Meera Iyer', rupees: 501, channel: 'cash', goalTitle: null),
    ]);
    await signInAndOpen(t, 'Aisha & Kabir');
    await goTab(t, 'Register');
    expect(find.text('Rohit Sharma'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'meera');
    await t.pump();
    expect(find.text('Meera Iyer'), findsOneWidget);
    expect(find.text('Rohit Sharma'), findsNothing);
  });

  testWidgets('guest page shows goal percentages only while rupee totals are switched off', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
      entries: [(name: 'Rohit Sharma', rupees: 45000, channel: 'upi', goalTitle: 'Honeymoon')],
    );
    final code = await shareCodeOf(id);
    final snapshot = await eventually(() async {
      final s = await adminDoc('publicSnapshots/$code');
      return s != null && (s['goals'] as List).single['pctFunded'] == 30 ? s : null;
    }, what: 'snapshot shows 30% funded');
    final goal = (snapshot['goals'] as List).single as Map<String, dynamic>;
    expect(goal.containsKey('confirmedPaise'), isFalse, reason: 'rupee totals stay private when the switch is off');
    expect(goal.containsKey('targetPaise'), isFalse);
  });

  testWidgets('guest page shows rupee totals once the couple switches them on', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      showTotals: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
      entries: [(name: 'Rohit Sharma', rupees: 45000, channel: 'upi', goalTitle: 'Honeymoon')],
    );
    final code = await shareCodeOf(id);
    final snapshot = await eventually(() async {
      final s = await adminDoc('publicSnapshots/$code');
      return s != null && (s['goals'] as List).single['confirmedPaise'] == 4500000 ? s : null;
    }, what: 'snapshot carries confirmedPaise 4500000');
    final goal = (snapshot['goals'] as List).single as Map<String, dynamic>;
    expect(goal['targetPaise'], 15000000);
    expect(goal['pctFunded'], 30);
  });
}
