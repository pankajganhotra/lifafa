import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/data/repo.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/domain/snapshot.dart';

void main() {
  late FakeFirebaseFirestore db;
  late LifafaRepo repo;
  late String id;

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = LifafaRepo(db);
    id = await repo.createEvent(uid: 'u1', type: 'wedding');
    await repo.updateEvent(id, {'coupleNames': 'Aisha & Kabir', 'vpa': 'a.k@okaxis', 'payeeName': 'Aisha Khan'});
    await repo.saveGoals(id, [
      Goal(id: '', title: 'Honeymoon', icon: 'plane', targetPaise: 1000000),
      Goal(id: '', title: 'Sofa', icon: 'sofa', targetPaise: 500000),
    ]);
  });

  Future<LifafaEvent> event() async => LifafaEvent.fromDoc(await db.collection('events').doc(id).get());
  Future<List<Goal>> goals() async => repo.goals(id).first;
  Future<Map<String, dynamic>?> snap() async =>
      (await db.collection('publicSnapshots').doc((await event()).shareCode).get()).data();

  test('a draft has no public snapshot; going live publishes one', () async {
    expect(await snap(), isNull);
    await repo.setStatus(id, 'live');
    final s = (await snap())!;
    expect(s['coupleNames'], 'Aisha & Kabir');
    expect((s['goals'] as List).map((g) => g['title']), ['Honeymoon', 'Sofa']);
    expect(s.keys.toSet(), {...snapshotFields, 'updatedAt'});
    await repo.setStatus(id, 'draft');
    expect(await snap(), isNull);
  });

  test('register entries update goal totals and the snapshot; delete + undo is exact', () async {
    await repo.setStatus(id, 'live');
    final g1 = (await goals()).first;
    final at = DateTime(2027, 2, 14);
    await repo.addEntry(id, Contribution(id: '', guestName: 'Rohit', channel: 'upi', amountPaise: 110000, goalId: g1.id, receivedAt: at));
    await repo.addEntry(id, Contribution(id: '', guestName: 'Meena', channel: 'cash', amountPaise: 400000, goalId: g1.id, receivedAt: at));
    expect((await goals()).first.confirmedPaise, 510000);
    expect(((await snap())!['goals'] as List).first['pctFunded'], 51);
    expect(((await snap())!['goals'] as List).first.containsKey('confirmedPaise'), isFalse);

    final entry = (await repo.register(id).first).firstWhere((c) => c.guestName == 'Meena');
    await repo.deleteEntry(id, entry.id);
    expect((await goals()).first.confirmedPaise, 110000);
    await repo.restoreEntry(id, entry);
    expect((await goals()).first.confirmedPaise, 510000);

    // Editing the same entry twice never double counts.
    await repo.updateEntry(id, Contribution(id: entry.id, guestName: 'Meena', channel: 'cash', amountPaise: 500000, goalId: g1.id, receivedAt: at));
    await repo.updateEntry(id, Contribution(id: entry.id, guestName: 'Meena', channel: 'cash', amountPaise: 500000, goalId: g1.id, receivedAt: at));
    expect((await goals()).first.confirmedPaise, 610000);
  });

  test('saving goals keeps totals of goals that stay and drops removed ones', () async {
    final [g1, g2] = await goals();
    await repo.addEntry(id, Contribution(id: '', guestName: 'R', channel: 'upi', amountPaise: 100000, goalId: g1.id, receivedAt: DateTime(2027)));
    await repo.saveGoals(id, [Goal(id: g1.id, title: 'Honeymoon in Bali', icon: 'plane', targetPaise: 2000000)]);
    final after = await goals();
    expect(after.length, 1);
    expect(after.single.title, 'Honeymoon in Bali');
    expect(after.single.confirmedPaise, 100000);
    expect(after.any((g) => g.id == g2.id), isFalse);
  });

  test('delete event removes everything including the public page', () async {
    await repo.setStatus(id, 'live');
    final code = (await event()).shareCode;
    await repo.deleteEvent(id);
    expect((await db.collection('events').doc(id).get()).exists, isFalse);
    expect((await db.collection('publicSnapshots').doc(code).get()).exists, isFalse);
    expect((await db.collection('events').doc(id).collection('goals').get()).docs, isEmpty);
  });

  test('deleteAccount removes every wishlist the user owns, with goals, register and guest page, and no one else\'s', () async {
    await repo.setStatus(id, 'live');
    await repo.addEntry(id, Contribution(id: '', guestName: 'Rohit', channel: 'upi', amountPaise: 110000, receivedAt: DateTime(2027, 2, 14)));
    final second = await repo.createEvent(uid: 'u1', type: 'housewarming');
    final other = await repo.createEvent(uid: 'u2', type: 'wedding');
    final code = (await event()).shareCode;

    await repo.deleteAccount('u1');

    expect((await db.collection('events').where('ownerUid', isEqualTo: 'u1').get()).docs, isEmpty);
    expect((await db.collection('events').doc(second).get()).exists, isFalse);
    expect((await db.collection('events').doc(id).collection('goals').get()).docs, isEmpty);
    expect((await db.collection('events').doc(id).collection('contributions').get()).docs, isEmpty);
    expect((await db.collection('publicSnapshots').doc(code).get()).exists, isFalse);
    expect((await db.collection('events').doc(other).get()).exists, isTrue);
  });

  test('claims: confirm adds a upi register entry and updates totals; deny adds nothing', () async {
    await repo.setStatus(id, 'live');
    final g1 = (await goals()).first;
    final claims = db.collection('events').doc(id).collection('claims');
    await claims.add({'guestName': 'Rohit', 'amountPaise': 110000, 'goalId': g1.id, 'note': 'hi', 'createdAt': Timestamp.fromDate(DateTime(2027, 2, 14))});
    await claims.add({'guestName': 'Nobody', 'amountPaise': 500000, 'goalId': g1.id, 'note': '', 'createdAt': Timestamp.fromDate(DateTime(2027, 2, 15))});
    var pending = await repo.claims(id).first;
    expect(pending.map((c) => c.guestName), ['Rohit', 'Nobody']);
    expect((await goals()).first.confirmedPaise, 0); // pending claims never move the bars

    await repo.confirmClaim(id, pending.first);
    await repo.denyClaim(id, pending.last.id);
    expect(await repo.claims(id).first, isEmpty);
    final reg = await repo.register(id).first;
    expect(reg.single.guestName, 'Rohit');
    expect(reg.single.channel, 'upi');
    expect(reg.single.goalId, g1.id);
    expect(reg.single.receivedAt, DateTime(2027, 2, 14));
    expect((await goals()).first.confirmedPaise, 110000);
  });
}
