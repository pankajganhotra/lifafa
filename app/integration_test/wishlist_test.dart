import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lifafa/ui/components/envelope.dart';
import 'package:material_ui/material_ui.dart';

import 'support/emulator.dart';
import 'support/seed.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('the wizard creates a draft wedding owned by the signed-in user', (t) async {
    final uid = await uidOf('owner');
    await signInThroughUi(t);
    await waitFor(t, find.text('New event'));
    await idle(t);
    await t.tap(find.text('New event'));
    await waitFor(t, find.byKey(const Key('wizard-names')));
    await t.enterText(find.byKey(const Key('wizard-names')), 'Aisha & Kabir');
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const Key('wizard-next')));
      await t.pumpAndSettle();
    }
    await t.tap(find.byKey(const Key('wizard-shagun')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wizard-next')));
    await waitFor(t, find.byType(NavigationBar));

    final owned = await FirebaseFirestore.instance.collection('events').where('ownerUid', isEqualTo: uid).get();
    expect(owned.docs, hasLength(1));
    final data = owned.docs.single.data();
    expect(data['type'], 'wedding');
    expect(data['status'], 'draft');
    expect(data['coHostUids'], isEmpty);
    expect(data['shareCode'], hasLength(9));
    expect(await adminDoc('publicSnapshots/${data['shareCode']}'), isNull, reason: 'a draft has no guest page');
  });

  testWidgets('edit details: names, occasion, thank-you and totals switch save to the wishlist', (t) async {
    final id = await seedWishlist();
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.byType(Envelope));
    await waitFor(t, find.text('About the celebration'));
    await typeInto(t, 'Your names', 'Riya & Dev');
    await t.enterText(find.widgetWithText(TextField, 'Thank-you line for guests'), 'Thanks from both of us.');
    await t.tap(find.byType(DropdownButtonFormField<String>));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Birthday').last);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byType(SwitchListTile));
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await waitGone(t, find.text('About the celebration'));
    await idle(t);

    final doc = (await adminDoc('events/$id'))!;
    expect(doc['coupleNames'], 'Riya & Dev');
    expect(doc['title'], 'Riya & Dev');
    expect(doc['type'], 'birthday');
    expect(doc['thankYou'], 'Thanks from both of us.');
    expect(doc['showTotals'], true);
    expect(await adminDoc('publicSnapshots/${doc['shareCode']}'), isNull, reason: 'a draft stays off the guest page');
  });

  testWidgets('UPI ID: a malformed ID is refused, a valid one is saved untested', (t) async {
    final id = await seedWishlist();
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.text('Add your UPI ID').first);
    await waitFor(t, find.byKey(const Key('vpa')));

    await t.enterText(find.byKey(const Key('vpa')), 'aisha-at-okaxis');
    await t.enterText(find.byKey(const Key('payee')), 'Aisha Mehta');
    await t.pump();
    expect(find.text('That does not look like a UPI ID'), findsOneWidget);
    await t.tap(find.byKey(const Key('save-upi'))); // Save is live, and refuses with the mistake named
    await t.pump();
    expect(find.text('That does not look like a UPI ID'), findsOneWidget);
    expect(find.byKey(const Key('save-upi')), findsOneWidget);

    await t.enterText(find.byKey(const Key('vpa')), 'Aisha@OKAxis');
    await t.pump();
    await t.tap(find.byKey(const Key('save-upi')));
    await waitGone(t, find.byKey(const Key('save-upi')));
    await idle(t);

    final doc = (await adminDoc('events/$id'))!;
    expect(doc['vpa'], 'aisha@okaxis');
    expect(doc['payeeName'], 'Aisha Mehta');
    expect(doc['upiTested'], false);
    expect(doc['status'], 'draft');
  });

  testWidgets('changing the UPI ID of a live wishlist takes its guest page offline until the new ID is tested', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
    );
    final code = await shareCodeOf(id);
    expect(await adminDoc('publicSnapshots/$code'), isNotNull);

    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.text('aisha@okaxis').first);
    await waitFor(t, find.byKey(const Key('vpa')));
    await t.enterText(find.byKey(const Key('vpa')), 'kabir@okaxis');
    await t.pump();
    await t.tap(find.byKey(const Key('save-upi')));
    await waitGone(t, find.byKey(const Key('save-upi')));
    await idle(t);

    final doc = (await adminDoc('events/$id'))!;
    expect(doc['vpa'], 'kabir@okaxis');
    expect(doc['upiTested'], false);
    expect(doc['status'], 'draft');
    expect(await adminDoc('publicSnapshots/$code'), isNull);
  });

  testWidgets('deleting a wishlist removes its goals, register and guest page', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
      entries: [(name: 'Rohit Sharma', rupees: 1100, channel: 'upi', goalTitle: 'Honeymoon')],
    );
    final code = await shareCodeOf(id);

    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.byIcon(Icons.more_vert));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Delete wishlist'));
    await waitFor(t, find.text('Delete this wishlist?'));
    await t.tap(find.widgetWithText(TextButton, 'Delete'));
    await waitFor(t, find.text('Your celebrations'));
    await idle(t, const Duration(seconds: 2));

    expect(await adminDoc('events/$id'), isNull);
    expect(await adminCount('events/$id/goals'), 0);
    expect(await adminCount('events/$id/contributions'), 0);
    expect(await adminDoc('publicSnapshots/$code'), isNull);
  });
}
