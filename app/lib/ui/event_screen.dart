import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import '../domain/models.dart';
import '../domain/snapshot.dart';
import '../domain/upi.dart';
import '../providers.dart';
import 'editors.dart';
import 'guests_screen.dart';
import 'invite_editor.dart';
import 'register_screen.dart';
import 'share_screen.dart';
import 'components/envelope.dart';
import 'components/goal_card.dart';
import 'theme.dart';

/// What still blocks going live. Empty = ready. The UPI self-test guards against a typo sending real
/// money to a stranger.
List<String> missingForLive(LifafaEvent e, List<Goal> goals) => [
      if (e.coupleNames.trim().isEmpty) 'Add your names',
      if (e.shagunOn) ...[
        if (goals.isEmpty) 'Add at least one goal',
        if (!isValidVpa(e.vpa) || e.payeeName.trim().isEmpty) 'Add your UPI ID',
        if (isValidVpa(e.vpa) && !e.upiTested) 'Send yourself ₹1 to test the UPI ID',
      ] else if (e.functions.isEmpty)
        'Add at least one function to your invitation',
    ];

class EventScreen extends ConsumerStatefulWidget {
  const EventScreen({super.key, required this.eventId});
  final String eventId;
  @override
  ConsumerState<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends ConsumerState<EventScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final ev = ref.watch(eventProvider(widget.eventId));
    final goals = ref.watch(goalsProvider(widget.eventId));
    final pending = ref.watch(claimsProvider(widget.eventId)).value?.length ?? 0;
    final e = ev.value;
    final g = goals.value;
    if (e == null || g == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: ev.hasError ? Text('${ev.error}') : const CircularProgressIndicator()));
    }
    final title = e.coupleNames.isEmpty ? (eventTypes[e.type] ?? 'Wishlist') : e.coupleNames;
    final body = switch (tab) {
      0 => WishlistTab(event: e, goals: g),
      1 => GuestsScreen(event: e),
      2 => RegisterScreen(event: e, goals: g),
      _ => ShareScreen(event: e),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'delete' && await _confirmDelete(context) && context.mounted) {
                Navigator.pop(context);
                await ref.read(repoProvider).deleteEvent(e.id);
              }
            },
            itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Delete wishlist'))],
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.checklist_outlined), label: 'Wishlist'),
          const NavigationDestination(icon: Icon(Icons.people_outline), label: 'Guests'),
          NavigationDestination(
            icon: Badge(
              key: const Key('claims-badge'),
              isLabelVisible: pending > 0,
              label: Text('$pending'),
              child: const Icon(Icons.menu_book_outlined),
            ),
            label: 'Register',
          ),
          const NavigationDestination(icon: Icon(Icons.ios_share), label: 'Share'),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete this wishlist?'),
          content: const Text('Your goals, guest replies, the shagun register and the guest page are removed. This cannot be undone.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.primary))),
          ],
        ),
      ) ??
      false;
}

class WishlistTab extends ConsumerWidget {
  const WishlistTab({super.key, required this.event, required this.goals});
  final LifafaEvent event;
  final List<Goal> goals;

  void _open(BuildContext context, Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = event;
    final missing = missingForLive(e, goals);
    final repo = ref.read(repoProvider);
    final k = context.tvcOrDefault;
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final state = switch (e.status) {
      'live' => EnvelopeState.live,
      'ended' => EnvelopeState.ended,
      _ => EnvelopeState.draft,
    };
    return ListView(
      padding: EdgeInsets.fromLTRB(k.lg, k.sm, k.lg, k.xxl),
      children: [
        GestureDetector(
          onTap: () => _open(context, DetailsForm(event: e)),
          child: Envelope(
            title: e.coupleNames,
            occasion: eventTypes[e.type] ?? 'Wishlist',
            date: e.date.isEmpty ? '' : longDate(e.date),
            state: state,
          ),
        ),
        const SectionLabel('Your invitation'),
        TvcCard(
          key: const Key('edit-invite'),
          onTap: () => _open(context, InviteEditor(event: e)),
          child: Row(children: [
            if (inviteThemes.containsKey(e.design)) ...[
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/themes/${e.design}.webp', width: 54, height: 78, fit: BoxFit.cover)),
              SizedBox(width: k.md),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(inviteThemes[e.design] ?? 'Pick a theme', style: Theme.of(context).textTheme.titleMedium),
                Text(e.functions.isEmpty ? 'Add your functions, so guests know where to come' : e.functions.map((f) => f.name).join(', '), style: muted),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
        if (e.shagunOn) ...[
        const SectionLabel('WHAT YOU ARE SAVING FOR'),
        for (final g in goals) ...[GoalCard(goal: g, onTap: () => _open(context, GoalsEditor(eventId: e.id, goals: goals))), SizedBox(height: k.sm)],
        TvcCard(
          onTap: () => _open(context, GoalsEditor(eventId: e.id, goals: goals)),
          padding: EdgeInsets.symmetric(horizontal: k.lg, vertical: k.md),
          child: Row(children: [
            const Icon(Icons.edit_outlined),
            SizedBox(width: k.md),
            Expanded(child: Text(goals.isEmpty ? 'Add goals' : 'Edit goals', style: Theme.of(context).textTheme.titleMedium)),
          ]),
        ),
        const SectionLabel('WHERE SHAGUN GOES'),
        TvcCard(
          onTap: () => _open(context, UpiSetup(event: e)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.vpa.isEmpty ? 'Add your UPI ID' : e.vpa, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  e.vpa.isEmpty
                      ? 'Guests pay straight to this UPI ID'
                      : e.upiTested
                          ? 'Tested · pays ${e.payeeName}'
                          : 'Not tested yet',
                  style: muted,
                ),
              ]),
            ),
            Icon(e.upiTested ? Icons.verified_outlined : Icons.chevron_right, color: e.upiTested ? k.positive : null),
          ]),
        ),
        ],
        SizedBox(height: k.xl),
        if (e.status == 'live') ...[
          Text(e.shagunOn ? 'Your wishlist is live. Guests can open the link and pay you.' : 'Your invitation is live. Guests can open the link and reply.', style: TextStyle(color: k.positive)),
          SizedBox(height: k.md),
          OutlinedButton(onPressed: () => repo.setStatus(e.id, 'ended'), child: const Text('Close the wishlist')),
        ] else ...[
          for (final m in missing)
            Padding(
              padding: EdgeInsets.only(bottom: k.sm),
              child: Row(children: [
                Icon(Icons.radio_button_unchecked, size: 18, color: scheme.onSurfaceVariant),
                SizedBox(width: k.sm),
                Expanded(child: Text(m)),
              ]),
            ),
          SizedBox(height: k.sm),
          FilledButton(
            key: const Key('go-live'),
            onPressed: missing.isEmpty ? () => repo.setStatus(e.id, 'live') : null,
            child: Text(e.status == 'ended' ? 'Open the wishlist again' : 'Go live'),
          ),
        ],
      ],
    );
  }
}
