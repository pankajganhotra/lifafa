import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tvc_core/tvc_core.dart';

import '../domain/models.dart';
import '../domain/money.dart';
import '../providers.dart';
import 'components/register_row.dart';

/// CSV of the register: name, channel, amount (rupees), goal, note, date.
String registerCsv(List<Contribution> entries, List<Goal> goals) {
  final goalName = {for (final g in goals) g.id: g.title};
  String cell(String s) => s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  final rows = [
    'Name,Channel,Amount (₹),Goal,Note,Date',
    for (final c in entries)
      [
        cell(c.guestName),
        channels[c.channel] ?? c.channel,
        (c.amountPaise / 100).toStringAsFixed(2),
        cell(goalName[c.goalId] ?? ''),
        cell(c.note),
        c.receivedAt.toIso8601String().substring(0, 10),
      ].join(','),
  ];
  return '${rows.join('\n')}\n';
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key, required this.event, required this.goals});
  final LifafaEvent event;
  final List<Goal> goals;
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  String query = '';

  // Writes are not awaited: offline at the venue they complete only when the phone reconnects, but the
  // Firestore cache shows them in the list straight away.
  void _add() => _edit(null);

  Future<void> _edit(Contribution? existing) async {
    final c = await showModalBottomSheet<Contribution>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => EntrySheet(goals: widget.goals, existing: existing),
    );
    if (c == null) return;
    final repo = ref.read(repoProvider);
    unawaited(existing == null ? repo.addEntry(widget.event.id, c) : repo.updateEntry(widget.event.id, c));
  }

  void _delete(Contribution c) {
    final repo = ref.read(repoProvider);
    unawaited(repo.deleteEntry(widget.event.id, c.id));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 5),
      content: Text('Removed ${c.guestName}'),
      action: SnackBarAction(label: 'Undo', onPressed: () => unawaited(repo.restoreEntry(widget.event.id, c))),
    ));
  }

  void _confirm(Claim c) {
    unawaited(ref.read(repoProvider).confirmClaim(widget.event.id, c));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added ${formatInr(c.amountPaise)} from ${c.guestName} to the register')));
  }

  Future<void> _deny(Claim c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Deny ${c.guestName}\u2019s ${formatInr(c.amountPaise)}?'),
        content: const Text('It will not be added to the register or count toward any goal.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Keep')),
          TextButton(key: const Key('deny-confirm'), onPressed: () => Navigator.pop(d, true), child: const Text('Deny')),
        ],
      ),
    );
    if (ok == true) unawaited(ref.read(repoProvider).denyClaim(widget.event.id, c.id));
  }

  Future<void> _export(List<Contribution> entries) async {
    final bytes = utf8.encode(registerCsv(entries, widget.goals));
    final name = widget.event.coupleNames.isEmpty ? 'shagun-register' : 'shagun-${widget.event.coupleNames}';
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'text/csv', name: '$name.csv')],
      fileNameOverrides: ['${name.replaceAll(RegExp(r'[^\w-]+'), '-')}.csv'],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final reg = ref.watch(registerProvider(widget.event.id));
    final claims = ref.watch(claimsProvider(widget.event.id)).value ?? const <Claim>[];
    return reg.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (all) {
        final q = query.trim().toLowerCase();
        final list = q.isEmpty ? all : all.where((c) => c.guestName.toLowerCase().contains(q) || c.note.toLowerCase().contains(q)).toList();
        final byChannel = <String, int>{};
        for (final c in all) {
          byChannel[c.channel] = (byChannel[c.channel] ?? 0) + c.amountPaise;
        }
        final total = byChannel.values.fold(0, (a, b) => a + b);
        final k = context.tvcOrDefault;
        final scheme = Theme.of(context).colorScheme;
        final muted = TextStyle(color: scheme.onSurfaceVariant);
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('add-entry'),
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('Add shagun'),
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(k.lg, k.sm, k.lg, 96),
            children: [
              TvcCard(
                hero: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(formatInr(total), key: const Key('register-total'), style: Theme.of(context).textTheme.displaySmall),
                  Text('${all.length} ${all.length == 1 ? 'entry' : 'entries'}', style: muted),
                  SizedBox(height: k.lg),
                  Wrap(spacing: k.lg, runSpacing: k.xs, children: [
                    for (final ch in channels.entries) Text('${ch.value} ${formatInr(byChannel[ch.key] ?? 0)}', style: muted),
                  ]),
                ]),
              ),
              ClaimsSection(claims: claims, goals: widget.goals, onConfirm: _confirm, onDeny: _deny),
              SizedBox(height: k.md),
              Row(children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search by name', isDense: true),
                  ),
                ),
                SizedBox(width: k.sm),
                IconButton.outlined(tooltip: 'Export CSV', onPressed: all.isEmpty ? null : () => _export(all), icon: const Icon(Icons.download_outlined)),
              ]),
              SizedBox(height: k.sm),
              if (all.isEmpty)
                Padding(
                  padding: EdgeInsets.all(k.xl),
                  child: Column(children: [
                    Icon(Icons.mail_outline, size: 48, color: scheme.onSurfaceVariant),
                    SizedBox(height: k.md),
                    Text('No shagun yet', style: Theme.of(context).textTheme.titleLarge),
                    SizedBox(height: k.sm),
                    Text(
                      'When a UPI payment arrives, its note says who sent it ("Shagun from …") and the goal they picked. Add it here and choose that goal under "Towards", along with cash envelopes and gifts.',
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ]),
                ),
              for (final c in list)
                Dismissible(
                  key: ValueKey(c.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: scheme.error.withValues(alpha: .12),
                    child: Icon(Icons.delete_outline, color: scheme.error),
                  ),
                  onDismissed: (_) => _delete(c),
                  child: RegisterRow(
                    entry: c,
                    goalTitle: c.goalId == null ? null : widget.goals.where((g) => g.id == c.goalId).firstOrNull?.title,
                    onTap: () => _edit(c),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Guests' "I've paid" claims waiting for the couple. Pending claims are not in any total.
class ClaimsSection extends StatelessWidget {
  const ClaimsSection({super.key, required this.claims, required this.goals, required this.onConfirm, required this.onDeny});
  final List<Claim> claims;
  final List<Goal> goals;
  final void Function(Claim) onConfirm;
  final void Function(Claim) onDeny;

  @override
  Widget build(BuildContext context) {
    if (claims.isEmpty) return const SizedBox.shrink();
    final k = context.tvcOrDefault;
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final when = MaterialLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(top: k.md),
      child: TvcCard(
        key: const Key('claims-section'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('To confirm (${claims.length})', style: Theme.of(context).textTheme.titleMedium),
          SizedBox(height: k.xs),
          Text('Check your UPI app for this payment before confirming.', style: muted),
          for (final c in claims) ...[
            SizedBox(height: k.md),
            Text('${c.guestName} · ${formatInr(c.amountPaise)}', style: Theme.of(context).textTheme.titleSmall),
            Text(
              [
                goals.where((g) => g.id == c.goalId).firstOrNull?.title ?? 'No particular goal',
                if (c.note.isNotEmpty) c.note,
                '${when.formatShortDate(c.createdAt)}, ${when.formatTimeOfDay(TimeOfDay.fromDateTime(c.createdAt))}',
              ].join(' · '),
              style: muted,
            ),
            SizedBox(height: k.xs),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(spacing: k.sm, children: [
                TextButton(key: Key('deny-${c.id}'), onPressed: () => onDeny(c), child: const Text('Deny')),
                FilledButton(key: Key('confirm-${c.id}'), onPressed: () => onConfirm(c), child: const Text('Confirm')),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

class EntrySheet extends StatefulWidget {
  const EntrySheet({super.key, required this.goals, this.existing});
  final List<Goal> goals;
  final Contribution? existing;
  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  late final name = TextEditingController(text: widget.existing?.guestName ?? '');
  late final amount = TextEditingController(
      text: widget.existing == null || widget.existing!.amountPaise == 0 ? '' : (widget.existing!.amountPaise / 100).toStringAsFixed(0));
  late final note = TextEditingController(text: widget.existing?.note ?? '');
  late String channel = widget.existing?.channel ?? 'upi';
  late String? goalId = widget.existing?.goalId ?? (widget.goals.length == 1 ? widget.goals.first.id : null);
  String? amountError;

  void _save() {
    if (name.text.trim().isEmpty) return;
    int paise = 0;
    // A gift (a mixer, a saree) may have no rupee value; money entries need an amount.
    if (!(channel == 'gift' && amount.text.trim().isEmpty)) {
      try {
        paise = parseRupeesToPaise(amount.text);
      } on MoneyError catch (e) {
        setState(() => amountError = e.message);
        return;
      }
    }
    Navigator.pop(
      context,
      Contribution(
        id: widget.existing?.id ?? '',
        guestName: name.text.trim(),
        channel: channel,
        amountPaise: paise,
        goalId: goalId,
        note: note.text.trim(),
        receivedAt: widget.existing?.receivedAt ?? DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentedButton<String>(
            segments: [for (final c in channels.entries) ButtonSegment(value: c.key, label: Text(c.value))],
            selected: {channel},
            onSelectionChanged: (s) => setState(() => channel = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('entry-name'),
            controller: name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'From', hintText: 'Rohit Sharma'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('entry-amount'),
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: channel == 'gift' ? 'Value (optional)' : 'Amount',
              prefixText: '₹ ',
              errorText: amountError,
            ),
          ),
          if (widget.goals.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: goalId,
              decoration: const InputDecoration(labelText: 'Towards'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('No particular goal')),
                for (final g in widget.goals) DropdownMenuItem<String?>(value: g.id, child: Text(g.title)),
              ],
              onChanged: (v) => setState(() => goalId = v),
            ),
          ],
          const SizedBox(height: 12),
          TextField(controller: note, maxLength: 280, decoration: const InputDecoration(labelText: 'Note (optional)')),
          FilledButton(key: const Key('entry-save'), onPressed: _save, child: Text(widget.existing == null ? 'Add' : 'Save')),
        ]),
      );
}
