import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models.dart';
import '../domain/snapshot.dart';
import '../providers.dart';
import 'theme.dart';

/// firestore.rules accepts replies for at most 8 functions.
const maxFunctions = 8;

/// One message per problem (empty = OK).
List<String> validateFunctions(List<EventFunction> rows) => [
      for (final (i, f) in rows.indexed) ...[
        if (f.name.trim().isEmpty) 'Function ${i + 1} needs a name',
        if (f.mapsUrl.isNotEmpty && !f.mapsUrl.startsWith('https://')) 'Function ${i + 1}: the map link must start with https://',
      ],
    ];

class _Row {
  _Row(EventFunction f)
      : id = f.id,
        date = f.date,
        time = f.time,
        name = TextEditingController(text: f.name),
        venue = TextEditingController(text: f.venue),
        maps = TextEditingController(text: f.mapsUrl);
  final String id;
  final TextEditingController name, venue, maps;
  String date, time;

  EventFunction get value =>
      EventFunction(id: id, name: name.text.trim(), date: date, time: time, venue: venue.text.trim(), mapsUrl: maps.text.trim());
  void dispose() {
    name.dispose();
    venue.dispose();
    maps.dispose();
  }
}

/// Everything on the invitation: theme, wording, functions and replies.
class InviteEditor extends ConsumerStatefulWidget {
  const InviteEditor({super.key, required this.event});
  final LifafaEvent event;
  @override
  ConsumerState<InviteEditor> createState() => _InviteEditorState();
}

class _InviteEditorState extends ConsumerState<InviteEditor> {
  late String design = inviteThemes.containsKey(widget.event.design) || templateDesigns.containsKey(widget.event.design) || occasionDesigns.containsKey(widget.event.design)
      ? widget.event.design
      : suggestedDesign[widget.event.type] ?? inviteThemes.keys.first;
  late final families = TextEditingController(text: widget.event.families);
  late final message = TextEditingController(text: widget.event.inviteMessage);
  late final rows = [for (final f in widget.event.functions) _Row(f)];
  late bool rsvpOpen = widget.event.rsvpOpen, shagunOn = widget.event.shagunOn;
  late String rsvpBy = widget.event.rsvpBy;
  List<String> errors = [];
  bool saving = false;

  @override
  void dispose() {
    families.dispose();
    message.dispose();
    for (final r in rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<String?> _pickDate(String current) async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(current) ?? DateTime.tryParse(widget.event.date) ?? now;
    final first = DateTime(now.year - 1), last = DateTime(now.year + 3);
    final d = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) || initial.isAfter(last) ? now : initial,
      firstDate: first,
      lastDate: last,
    );
    return d?.toIso8601String().substring(0, 10);
  }

  Future<void> _pickTime(_Row r) async {
    final p = r.time.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: p.length == 2 ? TimeOfDay(hour: int.tryParse(p[0]) ?? 19, minute: int.tryParse(p[1]) ?? 0) : const TimeOfDay(hour: 19, minute: 0),
    );
    if (t != null) setState(() => r.time = '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}');
  }

  void _add() {
    // Replies are stored against this id, so it must not repeat after a function is removed.
    final id = 'f${DateTime.now().microsecondsSinceEpoch}';
    setState(() => rows.add(_Row(EventFunction(id: id, name: '', date: widget.event.date))));
  }

  Future<void> _save() async {
    final functions = [for (final r in rows) r.value];
    final errs = validateFunctions(functions);
    setState(() => errors = errs);
    if (errs.isNotEmpty) return;
    setState(() => saving = true);
    final repo = ref.read(repoProvider);
    try {
      await repo.updateEvent(widget.event.id, {
        'design': design,
        'families': families.text.trim(),
        'inviteMessage': message.text.trim(),
        'functions': [for (final f in functions) f.toMap()],
        'rsvpOpen': rsvpOpen,
        'rsvpBy': rsvpBy,
        'shagunOn': shagunOn,
      });
      await repo.publish(widget.event.id);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => (saving = false, errors = ['Not saved. Check your connection and try again.']));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Your invitation')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          SizedBox(
            height: 262,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final t in inviteThemes.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Semantics(
                    button: true,
                    selected: design == t.key,
                    label: '${t.value} theme',
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: Key('theme-${t.key}'),
                      onTap: () => setState(() => design = t.key),
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 124,
                          height: 220,
                          clipBehavior: Clip.antiAlias,
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: design == t.key ? accent : rule, width: design == t.key ? 4 : 1),
                          ),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: paper2),
                          child: Image.asset('assets/themes/${t.key}.webp', fit: BoxFit.cover),
                        ),
                        const SizedBox(height: 8),
                        Text(t.value, style: TextStyle(fontSize: 16, fontWeight: design == t.key ? FontWeight.w700 : FontWeight.w500)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
          if (offeredDesigns(widget.event.type, design).isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Made for this occasion', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final id in offeredDesigns(widget.event.type, design))
                Semantics(
                  button: true,
                  selected: design == id,
                  label: '${occasionDesigns[id]!.name} design',
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: Key('theme-$id'),
                    onTap: () => setState(() => design = id),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: design == id ? accent : rule, width: design == id ? 4 : 1),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: Color(occasionDesigns[id]!.bg), borderRadius: BorderRadius.circular(10), border: Border.all(color: rule)),
                          alignment: Alignment.center,
                          child: Container(width: 16, height: 16, decoration: BoxDecoration(color: Color(occasionDesigns[id]!.accent), shape: BoxShape.circle)),
                        ),
                        const SizedBox(width: 10),
                        Text(occasionDesigns[id]!.name, style: TextStyle(fontSize: 16, fontWeight: design == id ? FontWeight.w700 : FontWeight.w500)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ],
          if (inviteThemes.containsKey(design))
          TextButton.icon(
            onPressed: () => launchUrl(Uri.parse(themeSampleUrl(design)), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.play_circle_outline),
            label: Text('See ${inviteThemes[design]} with music and motion'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('families'),
            controller: families,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Family line', hintText: 'With the blessings of Meera and Sanjay Mehta'),
          ),
          TextField(
            key: const Key('message'),
            controller: message,
            maxLength: 280,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Your message to guests', hintText: 'Three days of music, food and dancing.'),
          ),
          const SectionLabel('Functions'),
          for (final r in rows) _function(r),
          if (rows.length < maxFunctions)
            OutlinedButton.icon(key: const Key('add-function'), onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add a function')),
          const SectionLabel('Replies'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: rsvpOpen,
            onChanged: (v) => setState(() => rsvpOpen = v),
            title: const Text('Ask guests to reply'),
            subtitle: const Text('They choose how many people are coming to each function.'),
          ),
          if (rsvpOpen)
            OutlinedButton.icon(
              onPressed: () async {
                final d = await _pickDate(rsvpBy);
                if (d != null) setState(() => rsvpBy = d);
              },
              icon: const Icon(Icons.event_outlined),
              label: Text(rsvpBy.isEmpty ? 'Pick a reply-by date' : 'Reply by ${longDate(rsvpBy)}'),
            ),
          SwitchListTile(
            key: const Key('shagun-on'),
            contentPadding: EdgeInsets.zero,
            value: shagunOn,
            onChanged: (v) => setState(() => shagunOn = v),
            title: const Text('Let guests give shagun'),
            subtitle: const Text('Off: the page is only an invitation. No goals or UPI ID needed.'),
          ),
          for (final m in errors)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(m, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 16),
          FilledButton(key: const Key('save-invite'), onPressed: saving ? null : _save, child: Text(saving ? 'Saving' : 'Save invitation')),
        ]),
      );

  Widget _function(_Row r) => Padding(
        key: ValueKey(r.id),
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: TextField(
                key: Key('name-${r.id}'),
                controller: r.name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Function', hintText: 'Haldi, Sangeet, Wedding'),
              ),
            ),
            IconButton(
              tooltip: 'Remove this function',
              onPressed: () {
                setState(() => rows.remove(r));
                WidgetsBinding.instance.addPostFrameCallback((_) => r.dispose());
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(
              onPressed: () async {
                final d = await _pickDate(r.date);
                if (d != null) setState(() => r.date = d);
              },
              child: Text(r.date.isEmpty ? 'Pick the date' : longDate(r.date)),
            ),
            OutlinedButton(onPressed: () => _pickTime(r), child: Text(r.time.isEmpty ? 'Pick the time' : r.time)),
          ]),
          const SizedBox(height: 8),
          TextField(controller: r.venue, decoration: const InputDecoration(labelText: 'Venue', hintText: 'Rose Garden Lawns, Jaipur')),
          const SizedBox(height: 8),
          TextField(
            controller: r.maps,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Google Maps link (optional)', hintText: 'https://maps.app.goo.gl/...'),
          ),
        ]),
      );
}
