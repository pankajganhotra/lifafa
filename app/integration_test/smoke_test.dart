import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/emulator.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpEmulators);
  setUp(resetEmulators);

  testWidgets('owner signs in through the app and sees the empty home', (t) async {
    await pumpApp(t);
    await t.tap(find.text('Continue with Google'));
    await waitFor(t, find.text('Your celebrations'));
    await waitFor(t, find.textContaining('Start a wishlist'));
    expect(find.textContaining('Start a wishlist'), findsOneWidget);
  });
}
