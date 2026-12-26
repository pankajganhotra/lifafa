import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/snapshot.dart';
import '../domain/upi.dart';
import '../providers.dart';
import 'event_screen.dart';
import 'theme.dart';

const quickFunctions = ['Haldi', 'Mehendi', 'Sangeet', 'Wedding', 'Reception'];

/// Names are required; the rest of the steps can be skipped and finished later on the Invite tab.
String? validateWizardNames(String names) => names.trim().isEmpty ? 'Add your names to continue' : null;

/// The invitation date is the earliest function date.
String earliestDate(Iterable<EventFunction> fs) {
  final ds = [for (final f in fs) if (f.date.isNotEmpty) f.date]..sort();
  return ds.isEmpty ? '' : ds.first;
}

class _Fn {
  _Fn(String name) : name = TextEditingController(text: name), id = 'f${DateTime.now().microsecondsSinceEpoch}';
  final String id;
  final TextEditingController name;
  final venue = TextEditingController();
  String date = '';
}

class NewEventWizard extends ConsumerStatefulWidget {
  const NewEventWizard({super.key, required this.uid});
  final String uid;
  @override
  ConsumerState<NewEventWizard> createState() => _NewEventWizardState();
}

class _NewEventWizardState extends ConsumerState<NewEventWizard> {
  int step = 0;
  String type = 'wedding', design = suggestedDesign['wedding']!;
  final names = TextEditingController(), families = TextEditingController(), message = TextEditingController();
  final vpa = TextEditingController(), payee = TextEditingController();
  final fns = <_Fn>[];
  bool shagunOn = true, saving = false;
  String? error, draftId;

  static const titles = ['Names', 'Functions', 'Design', 'Shagun'];

  @override
  void dispose() {
    for (final c in [names, families, message, vpa, payee]) {
      c.dispose();
    }
    for (final f in fns) {
      f.name.dispose();
      f.venue.dispose();
    }
    super.dispose();
  }

  List<String> get designs => [...templateDesigns.keys, ...inviteThemes.keys, ...offeredDesigns(type, design)];

  Future<void> _pickDate(_Fn f) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(f.date) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (d != null) setState(() => f.date = d.toIso8601String().substring(0, 10));
  }

  void _next() {
    if (step == 0) {
      final err = validateWizardNames(names.text);
      if (err != null) return setState(() => error = err);
    }
    if (step == 1 && fns.any((f) => f.name.text.trim().isEmpty)) return setState(() => error = 'Give each function a name, or remove it');
    setState(() {
      error = null;
      step++;
    });
  }

  Future<void> _finish() async {
    if (shagunOn && vpa.text.trim().isNotEmpty && !isValidVpa(vpa.text.trim())) return setState(() => error = 'That UPI ID looks wrong. Check it, or skip it for now.');
    setState(() {
      saving = true;
      error = null;
    });
    final repo = ref.read(repoProvider);
    try {
      final functions = [for (final f in fns) EventFunction(id: f.id, name: f.name.text.trim(), date: f.date, venue: f.venue.text.trim())];
      // Reuse the draft on retry so a failed update never leaves a second event.
      final id = draftId ??= await repo.createEvent(uid: widget.uid, type: type);
      await repo.updateEvent(id, {
        'coupleNames': names.text.trim(),
        'title': names.text.trim(),
        'families': families.text.trim(),
        'date': earliestDate(functions),
        'design': design,
        'inviteMessage': message.text.trim(),
        'functions': [for (final f in functions) f.toMap()],
        'shagunOn': shagunOn,
        if (shagunOn) 'vpa': vpa.text.trim(),
        if (shagunOn) 'payeeName': payee.text.trim(),
      });
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => EventScreen(eventId: id)));
    } catch (_) {
      if (mounted) setState(() => (saving = false, error = 'Not saved. Check your connection and try again.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = step == titles.length - 1;
    return Scaffold(
      appBar: AppBar(title: Text('New event · ${step + 1} of ${titles.length}: ${titles[step]}')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        LinearProgressIndicator(value: (step + 1) / titles.length),
        const SizedBox(height: 16),
        [_names, _functions, _design, _shagun][step](),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 20),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          if (step > 0) OutlinedButton(onPressed: saving ? null : () => setState(() => step--), child: const Text('Back')),
          if (step > 0 && !last) TextButton(key: const Key('wizard-skip'), onPressed: _next, child: const Text('Skip')),
          FilledButton(
            key: const Key('wizard-next'),
            onPressed: saving ? null : (last ? _finish : _next),
            child: Text(last ? (saving ? 'Creating' : 'Create event') : 'Next'),
          ),
        ]),
      ]),
    );
  }

  Widget _names() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          key: const Key('wizard-names'),
          controller: names,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          decoration: const InputDecoration(labelText: 'Your names', hintText: 'Aisha & Kabir'),
        ),
        DropdownButtonFormField<String>(
          initialValue: type,
          decoration: const InputDecoration(labelText: 'Occasion'),
          items: [for (final e in eventTypes.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => setState(() {
            type = v ?? type;
            design = suggestedDesign[type] ?? inviteThemes.keys.first;
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: families,
          maxLength: 120,
          decoration: const InputDecoration(labelText: 'Family line (optional)', hintText: 'With the blessings of Meera and Sanjay Mehta'),
        ),
      ]);

  Widget _functions() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Which functions are you inviting guests to?', style: TextStyle(fontSize: 16)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in quickFunctions)
            ActionChip(label: Text(n), onPressed: fns.length >= maxFunctionsInWizard ? null : () => setState(() => fns.add(_Fn(n)))),
          ActionChip(
            key: const Key('add-custom'),
            avatar: const Icon(Icons.add, size: 18),
            label: const Text('Other'),
            onPressed: fns.length >= maxFunctionsInWizard ? null : () => setState(() => fns.add(_Fn(''))),
          ),
        ]),
        const SizedBox(height: 12),
        for (final f in fns)
          Padding(
            key: ValueKey(f.id),
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: TextField(controller: f.name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Function'))),
                IconButton(tooltip: 'Remove this function', onPressed: () => setState(() => fns.remove(f)), icon: const Icon(Icons.delete_outline)),
              ]),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => _pickDate(f), child: Text(f.date.isEmpty ? 'Pick the date' : longDate(f.date))),
              const SizedBox(height: 8),
              TextField(controller: f.venue, decoration: const InputDecoration(labelText: 'Venue')),
            ]),
          ),
        const Text('Time and Maps link can be added later on the Invite tab.', style: TextStyle(fontSize: 14)),
      ]);

  Widget _design() {
    final k = Theme.of(context).colorScheme;
    final occ = occasionDesigns[design];
    final tpl = templateDesigns[design];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Live preview: the chosen design with the names and date as guests will see them.
      Center(
        child: Container(
          key: const Key('wizard-preview'),
          width: 200,
          height: 300,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: Color(tpl?.bg ?? occ?.bg ?? 0xFFF3EBDD), border: Border.all(color: rule)),
          child: inviteThemes.containsKey(design)
              ? Image.asset('assets/themes/$design.webp', fit: BoxFit.cover)
              : tpl != null
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Container(height: 2, width: 60, color: Color(tpl.accent)),
                        const SizedBox(height: 16),
                        Text(names.text.trim().isEmpty ? 'Your names' : names.text.trim(), textAlign: TextAlign.center, style: TextStyle(color: Color(tpl.accent), fontSize: 24, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text('are getting married', textAlign: TextAlign.center, style: TextStyle(color: Color(tpl.ink), fontSize: 16)),
                      ]),
                    )
                  : Center(child: Container(width: 48, height: 48, decoration: BoxDecoration(color: Color(occ?.accent ?? 0xFFB5382F), shape: BoxShape.circle))),
        ),
      ),
      const SizedBox(height: 8),
      Text(names.text.trim(), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
      if (earliestDate(fns.map((f) => EventFunction(id: f.id, name: '', date: f.date))).isNotEmpty)
        Text(longDate(earliestDate(fns.map((f) => EventFunction(id: f.id, name: '', date: f.date)))), textAlign: TextAlign.center, style: TextStyle(color: k.onSurfaceVariant, fontSize: 16)),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final id in designs)
          ChoiceChip(
            key: Key('wizard-design-$id'),
            label: Text(templateDesigns[id]?.name ?? inviteThemes[id] ?? occasionDesigns[id]?.name ?? id),
            selected: design == id,
            onSelected: (_) => setState(() => design = id),
          ),
      ]),
      const SizedBox(height: 12),
      TextField(
        controller: message,
        maxLength: 280,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Your message to guests (optional)', hintText: 'Three days of music, food and dancing.'),
      ),
    ]);
  }

  Widget _shagun() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchListTile(
          key: const Key('wizard-shagun'),
          contentPadding: EdgeInsets.zero,
          value: shagunOn,
          onChanged: (v) => setState(() => shagunOn = v),
          title: const Text('Let guests give shagun'),
          subtitle: const Text('Off: invitation only. Guests pay straight to your UPI ID; we never touch the money.'),
        ),
        if (shagunOn) ...[
          TextField(controller: vpa, autocorrect: false, decoration: const InputDecoration(labelText: 'Your UPI ID', hintText: 'name@okaxis')),
          const SizedBox(height: 8),
          TextField(controller: payee, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name on your UPI account')),
          const SizedBox(height: 8),
          const Text('Send yourself ₹1 to test it, and add goals, from the Invite tab before going live.', style: TextStyle(fontSize: 16)),
        ],
      ]);
}

const maxFunctionsInWizard = 8;
