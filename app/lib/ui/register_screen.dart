import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/models.dart';
import '../domain/money.dart';
import '../providers.dart';
import 'theme.dart';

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
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('add-entry'),
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('Add shagun'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(formatInr(total), key: const Key('register-total'), style: Theme.of(context).textTheme.headlineMedium),
                    Text('${all.length} ${all.length == 1 ? 'entry' : 'entries'}', style: const TextStyle(color: inkSoft)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 16, runSpacing: 4, children: [
                      for (final ch in channels.entries) Text('${ch.value} ${formatInr(byChannel[ch.key] ?? 0)}', style: const TextStyle(color: inkSoft)),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search by name', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(tooltip: 'Export CSV', onPressed: all.isEmpty ? null : () => _export(all), icon: const Icon(Icons.download_outlined)),
              ]),
              const SizedBox(height: 8),
              if (all.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'When a UPI payment arrives, its note says who sent it ("Shagun from …"). Add it here, along with cash envelopes and gifts.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: inkSoft),
                  ),
                ),
              for (final c in list)
                Dismissible(
                  key: ValueKey(c.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: accent.withValues(alpha: .12),
                    child: const Icon(Icons.delete_outline, color: accent),
                  ),
                  onDismissed: (_) => _delete(c),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: Text(c.guestName),
                    subtitle: Text([
                      channels[c.channel] ?? c.channel,
                      if (c.goalId != null) widget.goals.where((g) => g.id == c.goalId).firstOrNull?.title ?? '',
                      if (c.note.isNotEmpty) c.note,
                    ].where((s) => s.isNotEmpty).join(' · ')),
                    trailing: Text(c.channel == 'gift' && c.amountPaise == 0 ? 'Gift' : formatInr(c.amountPaise),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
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
