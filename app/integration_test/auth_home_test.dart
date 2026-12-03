import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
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

  testWidgets('sign in with Google lands on the empty home', (t) async {
    await signInThroughUi(t);
    await waitFor(t, find.textContaining('Start a wishlist'));
    expect(find.textContaining('Start a wishlist'), findsOneWidget);
    expect(find.text('New wishlist'), findsOneWidget);
  });

  testWidgets("home lists only the signed-in owner's wishlists", (t) async {
    await seedWishlist(names: 'Aisha & Kabir');
    await seedWishlist(owner: 'stranger', names: 'Someone Else');
    await pumpApp(t);
    await t.tap(find.text('Continue with Google'));
    await waitFor(t, find.text('Aisha & Kabir'));
    expect(find.text('Someone Else'), findsNothing);
    expect(find.text('Draft'), findsOneWidget);
  });

  testWidgets('sign out returns to the sign-in screen', (t) async {
    await signInThroughUi(t);
    await t.tap(find.byIcon(Icons.account_circle_outlined));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Sign out'));
    await waitFor(t, find.text('Continue with Google'));
  });

  testWidgets('deleting the account removes wishlists, goals, register, guest page and the login', (t) async {
    final uid = await uidOf('owner');
    final id = await seedWishlist(
      status: 'live',
      vpa: 'aisha@okaxis',
      payee: 'Aisha Mehta',
      tested: true,
      goals: [(title: 'Honeymoon', rupees: 150000)],
      entries: [(name: 'Rohit Sharma', rupees: 1100, channel: 'upi', goalTitle: 'Honeymoon')],
    );
    final code = await shareCodeOf(id);
    expect(await adminDoc('publicSnapshots/$code'), isNotNull, reason: 'seeded live wishlist has a guest page');

    await signInAndOpen(t, 'Aisha & Kabir');
    await t.pageBack();
    await idle(t);
    await t.tap(find.byIcon(Icons.account_circle_outlined));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Delete account'));
    await waitFor(t, find.text('Delete account?'));
    await t.enterText(find.byKey(const Key('confirmDelete')), 'DELETE');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Delete'));
    await waitFor(t, find.text('Continue with Google'));
    await idle(t, const Duration(seconds: 2));

    expect(await adminDoc('events/$id'), isNull);
    expect(await adminCount('events/$id/goals'), 0);
    expect(await adminCount('events/$id/contributions'), 0);
    expect(await adminDoc('publicSnapshots/$code'), isNull);
    expect(await accountExists(uid), isFalse);
  });
}
