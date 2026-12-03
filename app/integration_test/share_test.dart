import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lifafa/domain/share_code.dart';
import 'package:lifafa/ui/components/envelope.dart';

import 'support/emulator.dart';
import 'support/seed.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(() async {
    await resetEmulators();
    EmulatorGoogle.googleAccount = 'owner';
  });

  testWidgets('a draft wishlist shows the share screen locked and has no guest page', (t) async {
    final id = await seedWishlist();
    final code = await shareCodeOf(id);
    await signInAndOpen(t, 'Aisha & Kabir');
    await goTab(t, 'Share');
    expect(find.byKey(const Key('share-locked')), findsOneWidget);
    expect(find.byKey(const Key('share-url')), findsNothing);
    expect(await adminDoc('publicSnapshots/$code'), isNull);
  });

  testWidgets('a complete wishlist goes live: guest page published and the share link shown', (t) async {
    final id = await seedWishlist(
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
    );
    final code = await shareCodeOf(id);
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.ensureVisible(find.byKey(const Key('go-live')));
    await t.tap(find.byKey(const Key('go-live')));
    await waitFor(t, find.text('Close the wishlist'));
    await idle(t);

    expect((await adminDoc('events/$id'))!['status'], 'live');
    final snapshot = await eventually(() => adminDoc('publicSnapshots/$code'), what: 'guest page published');
    expect(snapshot['status'], 'live');
    expect(snapshot['coupleNames'], 'Aisha & Kabir');

    await goTab(t, 'Share');
    expect(t.widget<SelectableText>(find.byKey(const Key('share-url'))).data, shareUrl(code));
  });

  testWidgets('a wishlist missing its UPI ID or goals cannot go live', (t) async {
    final id = await seedWishlist();
    await signInAndOpen(t, 'Aisha & Kabir');
    expect(find.text('Add at least one goal'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byKey(const Key('go-live'))).onPressed, isNull);
    expect((await adminDoc('events/$id'))!['status'], 'draft');
  });

  testWidgets('closing a live wishlist keeps the guest page up, marked as closed', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
    );
    final code = await shareCodeOf(id);
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.ensureVisible(find.text('Close the wishlist'));
    await t.tap(find.text('Close the wishlist'));
    await idle(t, const Duration(seconds: 1));

    expect((await adminDoc('events/$id'))!['status'], 'ended');
    expect((await adminDoc('publicSnapshots/$code'))!['status'], 'ended');
  });

  testWidgets('changing the names of a live wishlist updates the guest page', (t) async {
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
    );
    final code = await shareCodeOf(id);
    await signInAndOpen(t, 'Aisha & Kabir');
    await t.tap(find.byType(Envelope));
    await waitFor(t, find.text('About the celebration'));
    await t.enterText(find.widgetWithText(TextField, 'Your names'), 'Riya & Dev');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Save'));
    await waitGone(t, find.text('About the celebration'));
    await idle(t);

    expect((await adminDoc('events/$id'))!['coupleNames'], 'Riya & Dev');
    expect((await adminDoc('publicSnapshots/$code'))!['coupleNames'], 'Riya & Dev');
  });
}
