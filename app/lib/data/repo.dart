import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/models.dart';
import '../domain/share_code.dart';
import '../domain/snapshot.dart';

/// All Firestore access. No server: every write here is checked by firestore.rules, and the app itself
/// keeps goal totals and the public snapshot in step with the register.
class LifafaRepo {
  LifafaRepo(this.db);
  final FirebaseFirestore db;

  CollectionReference<Map<String, dynamic>> get _events => db.collection('events');
  CollectionReference<Map<String, dynamic>> _goals(String eventId) => _events.doc(eventId).collection('goals');
  CollectionReference<Map<String, dynamic>> _register(String eventId) =>
      _events.doc(eventId).collection('contributions');
  CollectionReference<Map<String, dynamic>> _claims(String eventId) => _events.doc(eventId).collection('claims');
  CollectionReference<Map<String, dynamic>> _rsvps(String eventId) => _events.doc(eventId).collection('rsvps');
  DocumentReference<Map<String, dynamic>> _snapshot(String code) => db.collection('publicSnapshots').doc(code);

  Stream<List<LifafaEvent>> myEvents(String uid) {
    final owned = _events.where('ownerUid', isEqualTo: uid).snapshots();
    return owned.map((q) => q.docs.map(LifafaEvent.fromDoc).toList()..sort((a, b) => a.date.compareTo(b.date)));
  }

  Stream<LifafaEvent?> event(String id) =>
      _events.doc(id).snapshots().map((d) => d.exists ? LifafaEvent.fromDoc(d) : null);

  Stream<List<Goal>> goals(String eventId) =>
      _goals(eventId).snapshots().map((q) => q.docs.map(Goal.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order)));

  Stream<List<Contribution>> register(String eventId) => _register(eventId)
      .snapshots()
      .map((q) => q.docs.map(Contribution.fromDoc).toList()..sort((a, b) => b.receivedAt.compareTo(a.receivedAt)));

  /// Guests' pending "I've paid" claims, oldest first.
  Stream<List<Claim>> claims(String eventId) => _claims(eventId)
      .snapshots()
      .map((q) => q.docs.map(Claim.fromDoc).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt)));

  Stream<List<Rsvp>> rsvps(String eventId) => _rsvps(eventId).snapshots().map((q) => q.docs.map(Rsvp.fromDoc).toList());

  /// Confirm: one batch creates the register entry (channel upi) and deletes the claim, then totals and the
  /// public snapshot are brought up to date.
  Future<void> confirmClaim(String eventId, Claim c) async {
    final batch = db.batch();
    batch.set(_register(eventId).doc(), c.toContribution().toMap());
    batch.delete(_claims(eventId).doc(c.id));
    await batch.commit();
    await _syncTotals(eventId);
  }

  /// Deny: the claim is deleted and counts nowhere.
  Future<void> denyClaim(String eventId, String claimId) => _claims(eventId).doc(claimId).delete();

  /// A new draft event with a free share code. Guests see nothing until it is published.
  Future<String> createEvent({required String uid, required String type}) async {
    // A list query over events is denied by the rules (other users' events); a published code is a readable doc.
    final code = await uniqueShareCode((c) async => (await _snapshot(c).get()).exists);
    final ref = _events.doc();
    // The code is reserved with the event, so nobody else can publish under it, even after this page is taken down.
    await (db.batch()
          ..set(ref, LifafaEvent(id: ref.id, ownerUid: uid, shareCode: code, type: type).toMap())
          ..set(db.collection('shareCodes').doc(code), {'eventId': ref.id}))
        .commit();
    return ref.id;
  }

  Future<void> updateEvent(String id, Map<String, dynamic> fields) => _events.doc(id).update(fields);

  /// Replace the goal list: keeps ids of goals that stay, deletes removed ones, recomputes totals.
  Future<void> saveGoals(String eventId, List<Goal> goals) async {
    final existing = await _goals(eventId).get();
    final register = await _register(eventId).get();
    final totals = totalsByGoal(register.docs.map(Contribution.fromDoc));
    final keep = goals.map((g) => g.id).where((id) => id.isNotEmpty).toSet();
    final batch = db.batch();
    for (final d in existing.docs) {
      if (!keep.contains(d.id)) batch.delete(d.reference);
    }
    for (final (i, g) in goals.indexed) {
      final ref = g.id.isEmpty ? _goals(eventId).doc() : _goals(eventId).doc(g.id);
      batch.set(ref, Goal(id: ref.id, title: g.title, icon: g.icon, order: i, targetPaise: g.targetPaise,
              confirmedPaise: totals[ref.id] ?? 0)
          .toMap());
    }
    await batch.commit();
    await publish(eventId);
  }

  Future<void> addEntry(String eventId, Contribution c) async {
    await _register(eventId).add(c.toMap());
    await _syncTotals(eventId);
  }

  Future<void> updateEntry(String eventId, Contribution c) async {
    await _register(eventId).doc(c.id).set(c.toMap());
    await _syncTotals(eventId);
  }

  /// Deletes an entry and returns it, so the UI can offer Undo (re-add with [restoreEntry]).
  Future<void> deleteEntry(String eventId, String entryId) async {
    await _register(eventId).doc(entryId).delete();
    await _syncTotals(eventId);
  }

  Future<void> restoreEntry(String eventId, Contribution c) async {
    await _register(eventId).doc(c.id).set(c.toMap());
    await _syncTotals(eventId);
  }

  /// Each goal's confirmedPaise = the sum of register entries pointing at it; then the public snapshot.
  Future<void> _syncTotals(String eventId) async {
    final goals = await _goals(eventId).get();
    final totals = totalsByGoal((await _register(eventId).get()).docs.map(Contribution.fromDoc));
    final batch = db.batch();
    for (final g in goals.docs) {
      final t = totals[g.id] ?? 0;
      if ((g.data()['confirmedPaise'] as num?)?.toInt() != t) batch.update(g.reference, {'confirmedPaise': t});
    }
    await batch.commit();
    await publish(eventId);
  }

  /// Writes publicSnapshots/<code> for a live or ended event; a draft has none (guests get a 404).
  Future<void> publish(String eventId) async {
    final e = LifafaEvent.fromDoc(await _events.doc(eventId).get());
    final ref = _snapshot(e.shareCode);
    if (e.status == 'draft') {
      if ((await ref.get()).exists) await ref.delete();
      return;
    }
    final goals = (await _goals(eventId).get()).docs.map(Goal.fromDoc).toList();
    await ref.set({...buildSnapshot(e, goals), 'updatedAt': FieldValue.serverTimestamp()});
  }

  Future<void> setStatus(String eventId, String status) async {
    await _events.doc(eventId).update({'status': status});
    await publish(eventId);
  }

  /// Removes the event, its goals and register, and its public page.
  /// Deletes every wishlist [uid] owns (goals, register and guest page included). The caller deletes the Auth user.
  Future<void> deleteAccount(String uid) async {
    for (final d in (await _events.where('ownerUid', isEqualTo: uid).get()).docs) {
      await deleteEvent(d.id);
    }
  }

  Future<void> deleteEvent(String eventId) async {
    final e = LifafaEvent.fromDoc(await _events.doc(eventId).get());
    final batch = db.batch();
    for (final d in (await _goals(eventId).get()).docs) {
      batch.delete(d.reference);
    }
    for (final d in (await _register(eventId).get()).docs) {
      batch.delete(d.reference);
    }
    for (final d in (await _claims(eventId).get()).docs) {
      batch.delete(d.reference);
    }
    for (final d in (await _rsvps(eventId).get()).docs) {
      batch.delete(d.reference);
    }
    batch.delete(_snapshot(e.shareCode));
    batch.delete(_events.doc(eventId));
    await batch.commit();
  }
}
