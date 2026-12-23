import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/repo.dart';
import 'domain/models.dart';

final repoProvider = Provider<LifafaRepo>((ref) => LifafaRepo(FirebaseFirestore.instance));

/// The signed-in user's uid, or null. Tests override this.
final uidProvider = StreamProvider<String?>((ref) => FirebaseAuth.instance.authStateChanges().map((u) => u?.uid));

final myEventsProvider = StreamProvider.family<List<LifafaEvent>, String>((ref, uid) => ref.watch(repoProvider).myEvents(uid));
final eventProvider = StreamProvider.family<LifafaEvent?, String>((ref, id) => ref.watch(repoProvider).event(id));
final goalsProvider = StreamProvider.family<List<Goal>, String>((ref, id) => ref.watch(repoProvider).goals(id));
final registerProvider =
    StreamProvider.family<List<Contribution>, String>((ref, id) => ref.watch(repoProvider).register(id));
final claimsProvider = StreamProvider.family<List<Claim>, String>((ref, id) => ref.watch(repoProvider).claims(id));
final rsvpsProvider = StreamProvider.family<List<Rsvp>, String>((ref, id) => ref.watch(repoProvider).rsvps(id));
