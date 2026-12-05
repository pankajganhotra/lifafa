import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/ui/components/envelope.dart';
import 'package:lifafa/ui/event_screen.dart';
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

  testWidgets('a co-host opens the wishlist and edits its names', (t) async {
    final id = await seedWishlist(coHosts: ['cohost']);
    await signInAs('cohost');
    await pumpScreen(t, EventScreen(eventId: id));
    await waitFor(t, find.byType(Envelope));
    await t.tap(find.byType(Envelope));
    await waitFor(t, find.text('About the celebration'));
    await typeInto(t, 'Your names', 'Co-hosted names');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await waitGone(t, find.text('About the celebration'));
    await idle(t);

    expect((await adminDoc('events/$id'))!['coupleNames'], 'Co-hosted names');
  });

  testWidgets('a co-host cannot change the UPI ID or the co-host list', (t) async {
    final id = await seedWishlist(vpa: 'aisha@okaxis', payee: 'Aisha Mehta', tested: true, coHosts: ['cohost']);
    await signInAs('cohost');
    final repo = repoAsSignedIn();
    await expectDenied(() => repo.updateEvent(id, {'vpa': 'evil@okaxis'}));
    await expectDenied(() => repo.updateEvent(id, {'coHostUids': <String>[]}));
    await expectDenied(() => repo.updateEvent(id, {'ownerUid': 'someone-else'}));
    expect((await adminDoc('events/$id'))!['vpa'], 'aisha@okaxis');
  });

  testWidgets('a co-host editing a live wishlist refreshes the guest page', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      coHosts: ['cohost'],
      goals: [(title: 'Honeymoon', rupees: 150000)],
    );
    final code = await shareCodeOf(id);
    await signInAs('cohost');
    final repo = repoAsSignedIn();
    await repo.updateEvent(id, {'coupleNames': 'Riya & Dev', 'title': 'Riya & Dev'});
    await expectLater(repo.publish(id), completes);

    expect((await adminDoc('publicSnapshots/$code'))!['coupleNames'], 'Riya & Dev');
  });

  testWidgets('a co-host recording shagun on a live wishlist keeps the guest page totals in step', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      coHosts: ['cohost'],
      goals: [(title: 'Honeymoon', rupees: 150000)],
    );
    final code = await shareCodeOf(id);
    final goalId = (await adminCollection('events/$id/goals')).single['id'] as String;
    await signInAs('cohost');
    final repo = repoAsSignedIn();
    await expectLater(
      repo.addEntry(id, Contribution(id: '', guestName: 'Cousin Ravi', channel: 'cash', amountPaise: 4500000, goalId: goalId, receivedAt: DateTime.now())),
      completes,
    );

    final snapshot = await eventually(() async {
      final s = await adminDoc('publicSnapshots/$code');
      return s != null && (s['goals'] as List).single['pctFunded'] == 30 ? s : null;
    }, what: 'guest page shows 30% funded');
    expect((snapshot['goals'] as List).single['pctFunded'], 30);
  });

  testWidgets('a stranger cannot read, change or delete another couple\'s wishlist', (t) async {
    final id = await seedWishlist(status: 'live', vpa: 'aisha@okaxis', payee: 'Aisha Mehta', tested: true,
        goals: [(title: 'Honeymoon', rupees: 150000)]);
    await signInAs('stranger');
    final repo = repoAsSignedIn();
    await expectDenied(() => FirebaseFirestore.instance.doc('events/$id').get(const GetOptions(source: Source.server)));
    await expectDenied(() => FirebaseFirestore.instance.collection('events/$id/goals').get(const GetOptions(source: Source.server)));
    await expectDenied(() => FirebaseFirestore.instance.collection('events/$id/contributions').get(const GetOptions(source: Source.server)));
    await expectDenied(() => repo.updateEvent(id, {'title': 'Hacked'}));
    await expectDenied(() => repo.deleteEvent(id));
    expect((await adminDoc('events/$id'))!['title'], 'Aisha & Kabir');
  });
}
