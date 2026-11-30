import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/snapshot.dart';
import '../providers.dart';
import 'event_screen.dart';
import 'theme.dart';

class LifafaApp extends StatelessWidget {
  const LifafaApp({super.key});
  @override
  Widget build(BuildContext context) =>
      MaterialApp(title: 'Shagun Lifafa', theme: lifafaTheme(), debugShowCheckedModeBanner: false, home: const AuthGate());
}

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(uidProvider);
    return uid.when(
      data: (u) => u == null ? const SignInScreen() : HomeScreen(uid: u),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
    );
  }
}

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});
  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool busy = false;
  String? error;

  Future<void> _signIn() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(authActionsProvider).signInWithGoogle();
    } on Exception catch (e) {
      if (mounted) setState(() => error = e is FirebaseAuthException ? (e.message ?? e.code) : '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Shagun Lifafa', style: t.headlineMedium),
              const SizedBox(height: 12),
              Text(
                'List what you are saving for. Guests give their shagun by UPI, straight to you, '
                'and you keep one register of every envelope, transfer and gift.',
                style: t.bodyLarge?.copyWith(color: inkSoft, height: 1.45),
              ),
              const Spacer(),
              if (error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(error!, style: const TextStyle(color: accent))),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: busy ? null : _signIn, child: Text(busy ? 'Signing in…' : 'Continue with Google')),
              ),
              const SizedBox(height: 12),
              Text('Money never passes through the app.', style: t.bodySmall?.copyWith(color: inkSoft)),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.uid});
  final String uid;

  Future<void> _new(BuildContext context, WidgetRef ref) async {
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, 8), child: Text('What are you celebrating?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
          for (final e in eventTypes.entries) ListTile(title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
        ]),
      ),
    );
    if (type == null || !context.mounted) return;
    final id = await ref.read(repoProvider).createEvent(uid: uid, type: type);
    if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => EventScreen(eventId: id)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(myEventsProvider(uid));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your celebrations'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (v) async {
              final auth = ref.read(authActionsProvider);
              if (v == 'signout') return auth.signOut();
              final ok = await showDialog<bool>(context: context, builder: (_) => const _DeleteAccountDialog());
              if (ok != true) return;
              await ref.read(repoProvider).deleteAccount(uid);
              await auth.deleteUser();
              await auth.signOut();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'signout', child: Text('Sign out')),
              PopupMenuItem(value: 'delete', child: Text('Delete account')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _new(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New wishlist'),
      ),
      body: events.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => list.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Start a wishlist for your wedding, griha pravesh or any celebration.',
                      textAlign: TextAlign.center, style: TextStyle(color: inkSoft, fontSize: 16)),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (c, i) {
                  final e = list[i];
                  final name = e.coupleNames.isEmpty ? 'Untitled ${eventTypes[e.type]?.toLowerCase() ?? 'event'}' : e.coupleNames;
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text([eventTypes[e.type] ?? '', if (e.date.isNotEmpty) longDate(e.date)].join(' · ')),
                      trailing: StatusChip(status: e.status),
                      onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => EventScreen(eventId: e.id))),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Owns its text controller so it outlives the dialog's closing animation.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();
  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('This deletes every wishlist, goal and register entry you made, takes your guest pages offline, '
              'and deletes your sign-in. It cannot be undone. Type DELETE to confirm.'),
          const SizedBox(height: 12),
          TextField(key: const Key('confirmDelete'), controller: _text, onChanged: (_) => setState(() {})),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _text.text == 'DELETE' ? () => Navigator.pop(context, true) : null,
            child: const Text('Delete'),
          ),
        ],
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'live' => ('Live', done),
      'ended' => ('Closed', inkSoft),
      _ => ('Draft', inkSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: color.withValues(alpha: .4))),
      child: Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
