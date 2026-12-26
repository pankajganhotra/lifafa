import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/billing.dart';
import 'package:lifafa/data/repo.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/providers.dart';
import 'package:lifafa/ui/app.dart';
import 'package:lifafa/ui/editors.dart';
import 'package:lifafa/ui/event_screen.dart';
import 'package:lifafa/ui/new_event_wizard.dart';
import 'package:lifafa/ui/register_screen.dart';
import 'package:lifafa/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

void main() {
  late FakeFirebaseFirestore db;
  late LifafaRepo repo;
  late String id;
  var unlocked = false;

  setUp(() async {
    unlocked = false;
    db = FakeFirebaseFirestore();
    repo = LifafaRepo(db);
    id = await repo.createEvent(uid: 'u1', type: 'wedding');
  });

  Future<void> pump(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(1080, 2400); // a tall phone, so the whole checklist is on screen
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [repoProvider.overrideWithValue(repo), uidProvider.overrideWith((ref) => Stream.value('u1')), unlockedProvider.overrideWith((ref) => Stream.value(unlocked))],
      child: MaterialApp(theme: lifafaTheme(), home: child),
    ));
    await t.pumpAndSettle();
  }

  FilledButton goLive(WidgetTester t) => t.widget<FilledButton>(find.byKey(const Key('go-live')));

  group('missingForLive', () {
    LifafaEvent ev({String vpa = 'a.k@okaxis', bool tested = true}) => LifafaEvent(
        id: 'e', ownerUid: 'u', shareCode: 'X', coupleNames: 'A & K', vpa: vpa, payeeName: 'Aisha', upiTested: tested);
    final g = [Goal(id: 'g', title: 'Sofa', targetPaise: 1000000)];
    test('ready only with names, goals, a valid UPI ID and a passed ₹1 test', () {
      expect(missingForLive(ev(), g), isEmpty);
      expect(missingForLive(ev(tested: false), g), ['Send yourself ₹1 to test the UPI ID']);
      expect(missingForLive(ev(vpa: 'bad'), g), ['Add your UPI ID']);
      expect(missingForLive(ev(), []), ['Add at least one goal']);
    });
    test('an invitation without shagun needs a function, not goals or UPI', () {
      LifafaEvent invite(List<EventFunction> f) =>
          LifafaEvent(id: 'e', ownerUid: 'u', shareCode: 'X', coupleNames: 'A & K', shagunOn: false, functions: f);
      expect(missingForLive(invite([]), []), ['Add at least one function to your invitation']);
      expect(missingForLive(invite([const EventFunction(id: 'f1', name: 'Haldi')]), []), isEmpty);
    });
  });

  testWidgets('Go live stays disabled until the UPI ID is tested', (t) async {
    await repo.updateEvent(id, {'coupleNames': 'Aisha & Kabir', 'vpa': 'a.k@okaxis', 'payeeName': 'Aisha Khan'});
    await repo.saveGoals(id, [Goal(id: '', title: 'Honeymoon', targetPaise: 1000000)]);
    await pump(t, EventScreen(eventId: id));
    expect(find.text('Send yourself ₹1 to test the UPI ID'), findsOneWidget);
    expect(goLive(t).onPressed, isNull);

    await repo.updateEvent(id, {'upiTested': true});
    await t.pumpAndSettle();
    expect(goLive(t).onPressed, isNotNull);
    await t.tap(find.byKey(const Key('go-live')));
    await t.pumpAndSettle();
    expect(find.textContaining('Your wishlist is live'), findsOneWidget);
    final code = LifafaEvent.fromDoc(await db.collection('events').doc(id).get()).shareCode;
    expect((await db.collection('publicSnapshots').doc(code).get()).exists, isTrue);
  });

  testWidgets('a wedding host can pick an occasion design', (t) async {
    await repo.updateEvent(id, {'coupleNames': 'Aisha & Kabir', 'status': 'live'});
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.byKey(const Key('edit-invite')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('theme-vivah')), findsOneWidget);
    expect(find.byKey(const Key('theme-godh')), findsNothing);
    await t.tap(find.byKey(const Key('theme-haldi')));
    await t.scrollUntilVisible(find.byKey(const Key('save-invite')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('save-invite')));
    await t.pumpAndSettle();
    final e = LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
    expect((await db.collection('publicSnapshots').doc(e.shareCode).get()).data()!['design'], 'haldi');
  });

  testWidgets('a couple can build an invitation and see it published', (t) async {
    await repo.updateEvent(id, {'coupleNames': 'Aisha & Kabir', 'status': 'live'});
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.byKey(const Key('edit-invite')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('theme-jheel')));
    await t.enterText(find.byKey(const Key('families')), 'With love from both families');
    await t.scrollUntilVisible(find.byKey(const Key('add-function')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('add-function')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('save-invite')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('save-invite')));
    await t.pumpAndSettle();
    expect(find.text('Function 1 needs a name'), findsOneWidget);

    await t.scrollUntilVisible(find.widgetWithText(TextField, 'Function'), -200, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.widgetWithText(TextField, 'Function'), 'Sangeet');
    await t.scrollUntilVisible(find.byKey(const Key('save-invite')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('save-invite')));
    await t.pumpAndSettle();
    final e = LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
    final snap = (await db.collection('publicSnapshots').doc(e.shareCode).get()).data()!;
    expect(snap['design'], 'jheel');
    expect(snap['families'], 'With love from both families');
    expect((snap['functions'] as List).single['name'], 'Sangeet');
  });

  testWidgets('guest replies: the latest one counts, and deleting the event removes them', (t) async {
    await repo.updateEvent(id, {'functions': [const EventFunction(id: 'f1', name: 'Haldi').toMap()]});
    final rsvps = db.collection('events').doc(id).collection('rsvps');
    await rsvps.add({'guestName': 'Ravi', 'replies': {'f1': 2}, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1))});
    await rsvps.add({'guestName': 'ravi ', 'replies': {'f1': 5}, 'note': 'Bringing the kids', 'createdAt': Timestamp.fromDate(DateTime(2026, 12, 2))});
    await rsvps.add({'guestName': 'Zoya', 'replies': {'f1': 999}, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2026, 12, 3))});
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.text('Guests'));
    await t.pumpAndSettle();
    expect(find.text('2 replies'), findsOneWidget);
    expect(find.text('25'), findsOneWidget); // 5 (latest from Ravi) + 20 (clamped)
    await repo.deleteEvent(id);
    expect((await rsvps.get()).docs, isEmpty);
  });

  testWidgets('free plan: the 31st household is saved but blurred; the purchase shows it', (t) async {
    await repo.updateEvent(id, {'functions': [const EventFunction(id: 'f1', name: 'Haldi').toMap()]});
    final rsvps = db.collection('events').doc(id).collection('rsvps');
    for (var i = 1; i <= 31; i++) {
      await rsvps.add({'guestName': 'Guest $i', 'replies': {'f1': 1}, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1, 0, i))});
    }
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.text('Guests'));
    await t.pumpAndSettle();
    expect((await rsvps.get()).docs.length, 31);
    expect(find.textContaining('1 reply is hidden'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('unlock-guests')), 300, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('unlock-guests')), findsOneWidget);
    expect(find.text('Unlock all guests for ₹499'), findsOneWidget);
    unlocked = true;
    await t.pumpWidget(const SizedBox());
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.text('Guests'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unlock-guests')), findsNothing);
    expect(find.textContaining('hidden'), findsNothing);
  });

  testWidgets('guest search filters the list', (t) async {
    await repo.updateEvent(id, {'functions': [const EventFunction(id: 'f1', name: 'Haldi').toMap()]});
    final rsvps = db.collection('events').doc(id).collection('rsvps');
    await rsvps.add({'guestName': 'Ravi', 'replies': {'f1': 2}, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2026, 12, 1))});
    await rsvps.add({'guestName': 'Zoya', 'replies': {'f1': 1}, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2026, 12, 2))});
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.text('Guests'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('guest-search')), 'zoy');
    await t.pumpAndSettle();
    expect(find.text('Ravi'), findsNothing);
    expect(find.text('Zoya'), findsOneWidget);
  });

  testWidgets('wizard needs names, then creates a draft event with its functions', (t) async {
    await pump(t, const NewEventWizard(uid: 'u1'));
    await t.tap(find.byKey(const Key('wizard-next')));
    await t.pumpAndSettle();
    expect(find.text('Add your names to continue'), findsOneWidget);
    await t.enterText(find.byKey(const Key('wizard-names')), 'Aisha & Kabir');
    await t.tap(find.byKey(const Key('wizard-next')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ActionChip, 'Haldi'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wizard-next')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('wizard-preview')), findsOneWidget);
    await t.tap(find.byKey(const Key('wizard-design-jheel')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('wizard-next')), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('wizard-next')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wizard-shagun')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('wizard-next')));
    await t.pumpAndSettle();
    final docs = (await db.collection('events').get()).docs.where((d) => d.id != id).toList();
    expect(docs.length, 1);
    final e = LifafaEvent.fromDoc(docs.single);
    expect((e.coupleNames, e.design, e.shagunOn, e.functions.single.name), ('Aisha & Kabir', 'jheel', false, 'Haldi'));
    expect(e.status, 'draft');
  });

  testWidgets('UPI test checkbox cannot be ticked before paying the ₹1', (t) async {
    final e = LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
    await pump(t, UpiSetup(event: e));
    await t.enterText(find.byKey(const Key('vpa')), 'a.k@okaxis');
    await t.enterText(find.byKey(const Key('payee')), 'Aisha Khan');
    await t.pump();
    expect(t.widget<CheckboxListTile>(find.byKey(const Key('tested'))).onChanged, isNull);
  });

  testWidgets('UPI form: empty and wrong name the mistake, right saves and says so', (t) async {
    final e = LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
    await pump(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => UpiSetup(event: e))), child: const Text('open')))));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('save-upi')));
    await t.pump();
    expect(find.text('Enter your UPI ID, like name@okaxis'), findsOneWidget);
    expect(find.text('Enter the name on the bank account'), findsOneWidget);
    await t.enterText(find.byKey(const Key('vpa')), 'nope');
    await t.tap(find.byKey(const Key('save-upi')));
    await t.pump();
    expect(find.text('That does not look like a UPI ID'), findsOneWidget);
    await t.enterText(find.byKey(const Key('vpa')), 'a.k@okaxis');
    await t.enterText(find.byKey(const Key('payee')), 'Aisha Khan');
    await t.tap(find.byKey(const Key('save-upi')));
    await t.pumpAndSettle();
    expect(find.text('UPI ID saved'), findsOneWidget);
  });

  testWidgets('Share tab is locked while the wishlist is a draft', (t) async {
    await pump(t, EventScreen(eventId: id));
    await t.tap(find.text('Share'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('share-locked')), findsOneWidget);
  });

  test('goal validation', () {
    expect(validateGoals([]), ['Add at least one goal']);
    expect(validateGoals([(title: 'Sofa', target: '50,000')]), isEmpty);
    expect(validateGoals([(title: '', target: '4,000')]), ['Goal 1 needs a name', 'Goal 1: The amount must be at least ₹5,000']);
    expect(validateGoals(List.filled(7, (title: 'x', target: '10000'))), contains('At most 6 goals'));
    expect(validateGoals([(title: 'x' * 41, target: '10000')]).single, contains('longer than 40'));
  });

  testWidgets('Register: add an entry, delete it, undo restores it', (t) async {
    await repo.saveGoals(id, [Goal(id: '', title: 'Honeymoon', targetPaise: 1000000)]);
    final e = LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
    final goals = await repo.goals(id).first;
    await pump(t, Scaffold(body: RegisterScreen(event: e, goals: goals)));

    await t.tap(find.byKey(const Key('add-entry')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('entry-name')), 'Rohit Sharma');
    await t.enterText(find.byKey(const Key('entry-amount')), '1,100');
    await t.tap(find.byKey(const Key('entry-save')));
    await t.pumpAndSettle();
    expect(find.text('Rohit Sharma'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('register-total'))).data, '₹1,100');
    expect((await repo.goals(id).first).single.confirmedPaise, 110000);

    await t.drag(find.text('Rohit Sharma'), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect(find.text('Rohit Sharma'), findsNothing);
    expect((await repo.goals(id).first).single.confirmedPaise, 0);
    await t.tap(find.text('Undo'));
    await t.pumpAndSettle();
    expect(find.text('Rohit Sharma'), findsOneWidget);
    expect((await repo.goals(id).first).single.confirmedPaise, 110000);
  });

  test('CSV export escapes and totals in rupees', () {
    final at = DateTime(2027, 2, 14);
    final csv = registerCsv([
      Contribution(id: '1', guestName: 'Sharma, Rohit', channel: 'upi', amountPaise: 110000, goalId: 'g', note: 'Best "wishes"', receivedAt: at),
      Contribution(id: '2', guestName: 'Meena', channel: 'gift', amountPaise: 0, receivedAt: at),
    ], [Goal(id: 'g', title: 'Honeymoon', targetPaise: 1)]);
    expect(csv.split('\n')[1], '"Sharma, Rohit",UPI,1100.00,Honeymoon,"Best ""wishes""",2027-02-14');
    expect(csv.split('\n')[2], 'Meena,Gift,0.00,,,2027-02-14');
  });

  testWidgets('Delete account needs DELETE typed, then removes the wishlists and signs out', (t) async {
    final auth = _FakeAuth();
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        repoProvider.overrideWithValue(repo),
        uidProvider.overrideWith((ref) => Stream.value('u1')),
        authActionsProvider.overrideWithValue(auth),
      ],
      child: MaterialApp(theme: lifafaTheme(), home: const HomeScreen(uid: 'u1')),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete account'));
    await t.pumpAndSettle();

    Finder confirm() => find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete'));
    ButtonStyleButton btn() => t.widget<ButtonStyleButton>(find.ancestor(of: confirm(), matching: find.bySubtype<ButtonStyleButton>()));
    expect(btn().onPressed, isNull);
    await t.enterText(find.byKey(const Key('confirmDelete')), 'DELETE');
    await t.pump();
    await t.tap(confirm());
    await t.pumpAndSettle();

    expect((await db.collection('events').where('ownerUid', isEqualTo: 'u1').get()).docs, isEmpty);
    expect(auth.calls, ['deleteUser', 'signOut']);
  });

  group('claims', () {
    Future<void> seed() async {
      await repo.saveGoals(id, [Goal(id: '', title: 'Honeymoon', targetPaise: 1000000)]);
      final g = (await repo.goals(id).first).first;
      await db.collection('events').doc(id).collection('claims').add({
        'guestName': 'Sunita', 'amountPaise': 210000, 'goalId': g.id, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2027, 2, 14, 18, 30)),
      });
    }

    testWidgets('Confirm adds a register row and removes the claim', (t) async {
      await seed();
      await pump(t, EventScreen(eventId: id));
      expect(find.byKey(const Key('claims-badge')), findsOneWidget);
      await t.tap(find.text('Shagun'));
      await t.pumpAndSettle();
      expect(find.text('To confirm (1)'), findsOneWidget);
      expect(find.text('Check your UPI app for this payment before confirming.'), findsOneWidget);
      expect(find.textContaining('Sunita · ₹2,100'), findsOneWidget);
      await t.tap(find.text('Confirm'));
      await t.pumpAndSettle();
      expect(find.text('To confirm (1)'), findsNothing);
      expect((await repo.register(id).first).single.guestName, 'Sunita');
      expect(find.text('Sunita'), findsOneWidget);
      expect((await repo.goals(id).first).first.confirmedPaise, 210000);
    });

    testWidgets('Deny asks first, then removes the claim and adds nothing', (t) async {
      await seed();
      await pump(t, EventScreen(eventId: id));
      await t.tap(find.text('Shagun'));
      await t.pumpAndSettle();
      await t.tap(find.text('Deny'));
      await t.pumpAndSettle();
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(find.text('To confirm (1)'), findsOneWidget);
      await t.tap(find.text('Deny'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('deny-confirm')));
      await t.pumpAndSettle();
      expect(find.text('To confirm (1)'), findsNothing);
      expect(await repo.register(id).first, isEmpty);
      expect((await repo.goals(id).first).first.confirmedPaise, 0);
    });
  });
}

class _FakeAuth implements AuthActions {
  final calls = <String>[];
  @override
  Future<void> deleteUser() async => calls.add('deleteUser');
  @override
  Future<void> signOut() async => calls.add('signOut');
  @override
  Future<void> signInWithGoogle() async => calls.add('signInWithGoogle');
}

