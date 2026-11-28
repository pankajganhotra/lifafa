import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/repo.dart';
import 'domain/models.dart';

final repoProvider = Provider<LifafaRepo>((ref) => LifafaRepo(FirebaseFirestore.instance));

/// The signed-in user's uid, or null. Tests override this.
final uidProvider = StreamProvider<String?>((ref) => FirebaseAuth.instance.authStateChanges().map((u) => u?.uid));

abstract class AuthActions {
  Future<void> signOut();

  /// Deletes the Auth user, signing in again with Google first if Firebase asks for a recent login.
  Future<void> deleteUser();
}

class FirebaseAuthActions implements AuthActions {
  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();

  @override
  Future<void> deleteUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      await user.reauthenticateWithProvider(GoogleAuthProvider());
      await user.delete();
    }
  }
}

final authActionsProvider = Provider<AuthActions>((_) => FirebaseAuthActions());

final myEventsProvider = StreamProvider.family<List<LifafaEvent>, String>((ref, uid) => ref.watch(repoProvider).myEvents(uid));
final eventProvider = StreamProvider.family<LifafaEvent?, String>((ref, id) => ref.watch(repoProvider).event(id));
final goalsProvider = StreamProvider.family<List<Goal>, String>((ref, id) => ref.watch(repoProvider).goals(id));
final registerProvider =
    StreamProvider.family<List<Contribution>, String>((ref, id) => ref.watch(repoProvider).register(id));
