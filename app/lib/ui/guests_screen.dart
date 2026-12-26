import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../billing.dart';
import '../domain/guests.dart';
import '../domain/models.dart';
import '../providers.dart';
import 'theme.dart';

/// Who is coming: totals per function, then every guest's latest reply. Free plan shows the first 30 households.
class GuestsScreen extends ConsumerStatefulWidget {
  const GuestsScreen({super.key, required this.event});
  final LifafaEvent event;
  @override
  ConsumerState<GuestsScreen> createState() => _GuestsScreenState();
}

class _GuestsScreenState extends ConsumerState<GuestsScreen> {
  String query = '';

  Future<void> _unlock() async {
    final err = await ref.read(buyUnlimitedProvider)();
    if (err != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }

  Future<void> _export(List<Rsvp> rows) async {
    final csv = guestsCsv(widget.event.functions, rows);
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(Uint8List.fromList(utf8.encode(csv)), mimeType: 'text/csv', name: 'guests.csv')],
      fileNameOverrides: const ['guests.csv'],
      text: 'Guest list',
    ));
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final data = ref.watch(rsvpsProvider(event.id));
    final unlocked = ref.watch(unlockedProvider).value ?? false;
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16);
    final all = data.value;
    if (all == null) {
      return Center(child: data.hasError ? const Text('Replies could not be loaded. Check your connection.') : const CircularProgressIndicator());
    }
    if (all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            event.functions.isEmpty
                ? 'Add your functions to the invitation, and guests can reply to each one.'
                : 'No replies yet. Share your invitation and they will show up here.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final replies = latestReplies(all);
    final heads = headCounts(replies);
    final homes = householdCounts(replies);
    // Arrival order decides who is locked, so a reply never moves in and out of the free 30.
    final rank = {for (final (i, r) in householdsOf(replies).indexed) r: i};
    bool locked(Rsvp r) => !unlocked && (rank[r] ?? 0) >= freeHouseholds;
    final shown = [for (final r in replies.reversed) if (matchesSearch(r, query)) r]
      ..sort((a, b) => (locked(a) ? 1 : 0).compareTo(locked(b) ? 1 : 0));
    final exportRows = [for (final r in replies.reversed) if (!locked(r)) r];
    final lockedCount = replies.where(locked).length;
    var unlockShown = false;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const SectionLabel('Coming to each function'),
      for (final f in event.functions)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Text(f.name),
          subtitle: Text(homes[f.id] == 1 ? '1 household' : '${homes[f.id] ?? 0} households', style: muted),
          trailing: Text('${heads[f.id] ?? 0}', style: Theme.of(context).textTheme.headlineSmall),
        ),
      SectionLabel(replies.length == 1 ? '1 reply' : '${replies.length} replies'),
      TextField(
        key: const Key('guest-search'),
        onChanged: (v) => setState(() => query = v),
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search by name, phone or note'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const Key('export-csv'),
        onPressed: () => _export(exportRows),
        icon: const Icon(Icons.ios_share),
        label: const Text('Export CSV'),
      ),
      if (lockedCount > 0) ...[
        const SizedBox(height: 8),
        Text('$lockedCount ${lockedCount == 1 ? 'reply is' : 'replies are'} hidden on the free plan. Every reply is saved.', style: muted),
      ],
      const SizedBox(height: 8),
      for (final r in shown) ...[
        if (locked(r) && !unlockShown && (unlockShown = true))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FilledButton(key: const Key('unlock-guests'), onPressed: _unlock, child: const Text('Unlock all guests for ₹499')),
          ),
        _tile(r, locked(r), muted),
      ],
    ]);
  }

  Widget _tile(Rsvp r, bool isLocked, TextStyle muted) {
    final functions = widget.event.functions;
    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(r.guestName),
      subtitle: Text(
        [
          [for (final f in functions) if ((r.replies[f.id] ?? 0) > 0) '${f.name}: ${r.replies[f.id]}'].join(', ').ifEmpty('Cannot come'),
          if (r.phone.isNotEmpty) r.phone,
          if (r.note.isNotEmpty) r.note,
        ].join('\n'),
        style: muted,
      ),
    );
    if (!isLocked) return tile;
    return ExcludeSemantics(
      child: ClipRect(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6), child: IgnorePointer(child: tile))),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
