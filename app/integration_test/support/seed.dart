import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lifafa/domain/models.dart';

import 'emulator.dart';

/// Creates a wishlist as [owner] through the real repo (so firestore.rules apply), then signs out.
/// Returns the event id. Goal targets and entry amounts are in whole rupees.
Future<String> seedWishlist({
  String owner = 'owner',
  String type = 'wedding',
  String names = 'Aisha & Kabir',
  String status = 'draft',
  String vpa = '',
  String payee = '',
  bool tested = false,
  bool showTotals = false,
  List<String> coHosts = const [],
  List<({String title, int rupees})> goals = const [],
  List<({String name, int rupees, String channel, String? goalTitle})> entries = const [],
}) async {
  final coHostUids = [for (final c in coHosts) await uidOf(c)];
  final uid = await signInAs(owner);
  final repo = repoAsSignedIn();
  final id = await repo.createEvent(uid: uid, type: type);
  await repo.updateEvent(id, {
    'title': names,
    'coupleNames': names,
    'date': '2027-02-14',
    'thankYou': 'Thank you for being part of our day.',
    'vpa': vpa,
    'payeeName': payee,
    'upiTested': tested,
    'showTotals': showTotals,
    'coHostUids': coHostUids,
  });
  if (goals.isNotEmpty) {
    await repo.saveGoals(id, [for (final g in goals) Goal(id: '', title: g.title, targetPaise: g.rupees * 100)]);
  }
  final goalIds = {
    for (final d in (await FirebaseFirestore.instance.collection('events/$id/goals').get()).docs)
      (d.data()['title'] as String): d.id,
  };
  for (final e in entries) {
    await repo.addEntry(
      id,
      Contribution(
        id: '',
        guestName: e.name,
        channel: e.channel,
        amountPaise: e.rupees * 100,
        goalId: e.goalTitle == null ? null : goalIds[e.goalTitle],
        receivedAt: DateTime.now(),
      ),
    );
  }
  if (status != 'draft') await repo.setStatus(id, status);
  await FirebaseAuth.instance.signOut();
  return id;
}

Future<String> shareCodeOf(String eventId) async => (await adminDoc('events/$eventId'))!['shareCode'] as String;
