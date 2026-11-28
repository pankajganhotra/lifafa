import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/money.dart';
import '../domain/upi.dart';
import '../providers.dart';
import 'editors.dart';
import 'register_screen.dart';
import 'share_screen.dart';
import 'theme.dart';

/// What still blocks going live. Empty = ready. The UPI self-test guards against a typo sending real
/// money to a stranger.
List<String> missingForLive(LifafaEvent e, List<Goal> goals) => [
      if (e.coupleNames.trim().isEmpty) 'Add your names',
      if (goals.isEmpty) 'Add at least one goal',
      if (!isValidVpa(e.vpa) || e.payeeName.trim().isEmpty) 'Add your UPI ID',
      if (isValidVpa(e.vpa) && !e.upiTested) 'Send yourself ₹1 to test the UPI ID',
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
    final e = ev.value;
    final g = goals.value;
    if (e == null || g == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: ev.hasError ? Text('${ev.error}') : const CircularProgressIndicator()));
    }
    final title = e.coupleNames.isEmpty ? (eventTypes[e.type] ?? 'Wishlist') : e.coupleNames;
    final body = switch (tab) {
      0 => WishlistTab(event: e, goals: g),
      1 => RegisterScreen(event: e, goals: g),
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
        backgroundColor: paper2,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.checklist_outlined), label: 'Wishlist'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Register'),
          NavigationDestination(icon: Icon(Icons.ios_share), label: 'Share'),
        ],
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete this wishlist?'),
          content: const Text('Your goals, the shagun register and the guest page are removed. This cannot be undone.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep it')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: accent))),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        const SectionLabel('ABOUT'),
        Card(
          child: ListTile(
            title: Text(e.coupleNames.isEmpty ? 'Your names and date' : e.coupleNames),
            subtitle: Text([eventTypes[e.type] ?? '', if (e.date.isNotEmpty) e.date].join(' · ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(context, DetailsForm(event: e)),
          ),
        ),
        const SectionLabel('WHAT YOU ARE SAVING FOR'),
        Card(
          child: Column(children: [
            for (final g in goals) GoalTile(goal: g),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(goals.isEmpty ? 'Add goals' : 'Edit goals'),
              onTap: () => _open(context, GoalsEditor(eventId: e.id, goals: goals)),
            ),
          ]),
        ),
        const SectionLabel('WHERE SHAGUN GOES'),
        Card(
          child: ListTile(
            title: Text(e.vpa.isEmpty ? 'Add your UPI ID' : e.vpa),
            subtitle: Text(e.vpa.isEmpty
                ? 'Guests pay straight to this UPI ID'
                : e.upiTested
                    ? 'Tested · pays ${e.payeeName}'
                    : 'Not tested yet'),
            trailing: Icon(e.upiTested ? Icons.verified_outlined : Icons.chevron_right, color: e.upiTested ? done : null),
            onTap: () => _open(context, UpiSetup(event: e)),
          ),
        ),
        const SizedBox(height: 24),
        if (e.status == 'live') ...[
          const Text('Your wishlist is live. Guests can open the link and pay you.', style: TextStyle(color: done)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => repo.setStatus(e.id, 'ended'), child: const Text('Close the wishlist')),
        ] else ...[
          for (final m in missing)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                const Icon(Icons.radio_button_unchecked, size: 18, color: inkSoft),
                const SizedBox(width: 8),
                Expanded(child: Text(m)),
              ]),
            ),
          const SizedBox(height: 8),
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

class GoalTile extends StatelessWidget {
  const GoalTile({super.key, required this.goal});
  final Goal goal;
  static const icons = {
    'plane': Icons.flight_outlined,
    'home': Icons.home_outlined,
    'sofa': Icons.weekend_outlined,
    'car': Icons.directions_car_outlined,
    'gift': Icons.card_giftcard_outlined,
  };
  @override
  Widget build(BuildContext context) => ListTile(
        leading: CircleAvatar(backgroundColor: paper2, foregroundColor: ink, child: Icon(icons[goal.icon] ?? Icons.card_giftcard_outlined)),
        title: Text(goal.title),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: goal.pctFunded / 100, minHeight: 6, backgroundColor: paper2, color: accent),
          ),
          const SizedBox(height: 4),
          Text('${formatInr(goal.confirmedPaise)} of ${formatInr(goal.targetPaise)} · ${goal.pctFunded}%'),
        ]),
      );
}
