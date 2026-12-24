import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../providers.dart';
import 'theme.dart';

/// Who is coming: head count per function, then every guest's latest reply.
class GuestsScreen extends ConsumerWidget {
  const GuestsScreen({super.key, required this.event});
  final LifafaEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(rsvpsProvider(event.id));
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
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
    return ListView(padding: const EdgeInsets.all(16), children: [
      const SectionLabel('Coming to each function'),
      for (final f in event.functions)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Text(f.name),
          trailing: Text('${heads[f.id] ?? 0}', style: Theme.of(context).textTheme.headlineSmall),
        ),
      SectionLabel(replies.length == 1 ? '1 reply' : '${replies.length} replies'),
      for (final r in replies)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Text(r.guestName),
          subtitle: Text(
            [
              [for (final f in event.functions) if ((r.replies[f.id] ?? 0) > 0) '${f.name}: ${r.replies[f.id]}'].join(', ').ifEmpty('Cannot come'),
              if (r.phone.isNotEmpty) r.phone,
              if (r.note.isNotEmpty) r.note,
            ].join('\n'),
            style: muted,
          ),
        ),
    ]);
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
