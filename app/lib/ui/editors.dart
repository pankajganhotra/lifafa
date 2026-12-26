import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/models.dart';
import '../domain/money.dart';
import '../domain/upi.dart';
import 'package:tvc_core/tvc_core.dart' show TvcFeedback;
import '../providers.dart';
import 'components/goal_card.dart';
import 'theme.dart';

const maxGoals = 6;
const maxGoalTitle = 40;

class DetailsForm extends ConsumerStatefulWidget {
  const DetailsForm({super.key, required this.event});
  final LifafaEvent event;
  @override
  ConsumerState<DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<DetailsForm> {
  late final names = TextEditingController(text: widget.event.coupleNames);
  late final thanks = TextEditingController(text: widget.event.thankYou);
  late String type = widget.event.type;
  late String date = widget.event.date;
  late bool showTotals = widget.event.showTotals;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(date) ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null) setState(() => date = picked.toIso8601String().substring(0, 10));
  }

  final namesFocus = FocusNode();
  String? namesError;

  Future<void> _save() async {
    if (names.text.trim().isEmpty) {
      setState(() => namesError = 'Add your names, like Aisha & Kabir');
      namesFocus.requestFocus();
      return;
    }
    final repo = ref.read(repoProvider);
    try {
      await repo.updateEvent(widget.event.id, {
        'coupleNames': names.text.trim(),
        'title': names.text.trim(),
        'type': type,
        'date': date,
        'thankYou': thanks.text.trim(),
        'showTotals': showTotals,
      });
      await repo.publish(widget.event.id);
    } catch (e) {
      if (mounted) TvcFeedback.failed(context, e, action: 'save your details');
      return;
    }
    if (!mounted) return;
    TvcFeedback.done(context, 'Saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('About the celebration')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
            controller: names,
            focusNode: namesFocus,
            textCapitalization: TextCapitalization.words,
            maxLength: 60,
            onChanged: (_) {
              if (namesError != null) setState(() => namesError = null);
            },
            decoration: InputDecoration(labelText: 'Your names', hintText: 'Aisha & Kabir', errorText: namesError),
          ),
          DropdownButtonFormField<String>(
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Occasion'),
            items: [for (final e in eventTypes.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => type = v ?? type),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined),
            label: Text(date.isEmpty ? 'Pick the date' : date),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: thanks,
            maxLength: 200,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Thank-you line for guests', hintText: 'Shown after a guest pays'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: showTotals,
            onChanged: (v) => setState(() => showTotals = v),
            title: const Text('Show rupee totals to guests'),
            subtitle: const Text('Off: guests only see how far along each goal is, in percent.'),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ]),
      );
}

/// Draft goal row while editing.
class _Draft {
  _Draft(this.id, String title, this.icon, String target)
      : title = TextEditingController(text: title),
        target = TextEditingController(text: target);
  final String id;
  final TextEditingController title, target;
  String icon;
}

/// Checks a goal list; returns one message per problem (empty = OK). Used by the editor and tests.
List<String> validateGoals(List<({String title, String target})> rows) {
  final errs = <String>[];
  if (rows.isEmpty) errs.add('Add at least one goal');
  if (rows.length > maxGoals) errs.add('At most $maxGoals goals');
  for (final (i, r) in rows.indexed) {
    final n = i + 1;
    if (r.title.trim().isEmpty) errs.add('Goal $n needs a name');
    if (r.title.trim().length > maxGoalTitle) errs.add('Goal $n: name is longer than $maxGoalTitle letters');
    try {
      parseRupeesToPaise(r.target, min: minTargetPaise, max: maxTargetPaise);
    } on MoneyError catch (e) {
      errs.add('Goal $n: ${e.message}');
    }
  }
  return errs;
}

class GoalsEditor extends ConsumerStatefulWidget {
  const GoalsEditor({super.key, required this.eventId, required this.goals});
  final String eventId;
  final List<Goal> goals;
  @override
  ConsumerState<GoalsEditor> createState() => _GoalsEditorState();
}

class _GoalsEditorState extends ConsumerState<GoalsEditor> {
  late final rows = [
    for (final g in widget.goals) _Draft(g.id, g.title, g.icon, (g.targetPaise ~/ 100).toString()),
    if (widget.goals.isEmpty) _Draft('', '', 'plane', ''),
  ];
  List<String> errors = [];
  bool saving = false;

  Future<void> _save() async {
    final errs = validateGoals([for (final r in rows) (title: r.title.text, target: r.target.text)]);
    setState(() => errors = errs);
    if (errs.isNotEmpty) return;
    setState(() => saving = true);
    try {
      await ref.read(repoProvider).saveGoals(widget.eventId, [
        for (final r in rows)
          Goal(
            id: r.id,
            title: r.title.text.trim(),
            icon: r.icon,
            targetPaise: parseRupeesToPaise(r.target.text, min: minTargetPaise, max: maxTargetPaise),
          ),
      ]);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      TvcFeedback.failed(context, e, action: 'save your goals');
      return;
    }
    if (!mounted) return;
    TvcFeedback.done(context, 'Goals saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Goals')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Up to six things you are saving for, like a honeymoon or the first home.', style: TextStyle(color: inkSoft)),
          const SizedBox(height: 12),
          for (final (i, r) in rows.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    Row(children: [
                      DropdownButton<String>(
                        value: r.icon,
                        underline: const SizedBox(),
                        items: [
                          for (final ic in goalIcons.entries)
                            DropdownMenuItem(value: ic.key, child: Icon(goalIconData[ic.key], semanticLabel: ic.value)),
                        ],
                        onChanged: (v) => setState(() => r.icon = v ?? r.icon),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: Key('goal-title-$i'),
                          controller: r.title,
                          maxLength: maxGoalTitle,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(labelText: 'Goal', hintText: 'Honeymoon in Goa'),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => rows.removeAt(i)),
                      ),
                    ]),
                    TextField(
                      key: Key('goal-target-$i'),
                      controller: r.target,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Target in rupees', prefixText: '₹ ', hintText: '1,50,000'),
                    ),
                  ]),
                ),
              ),
            ),
          if (rows.length < maxGoals)
            OutlinedButton.icon(
              onPressed: () => setState(() => rows.add(_Draft('', '', 'gift', ''))),
              icon: const Icon(Icons.add),
              label: const Text('Add a goal'),
            ),
          for (final e in errors) Padding(padding: const EdgeInsets.only(top: 8), child: Text(e, style: const TextStyle(color: accent))),
          const SizedBox(height: 16),
          FilledButton(key: const Key('save-goals'), onPressed: saving ? null : _save, child: const Text('Save goals')),
        ]),
      );
}

class UpiSetup extends ConsumerStatefulWidget {
  const UpiSetup({super.key, required this.event});
  final LifafaEvent event;
  @override
  ConsumerState<UpiSetup> createState() => _UpiSetupState();
}

class _UpiSetupState extends ConsumerState<UpiSetup> {
  late final vpa = TextEditingController(text: widget.event.vpa);
  late final payee = TextEditingController(text: widget.event.payeeName);
  late bool tested = widget.event.upiTested;
  bool launched = false;

  Future<void> _testPay() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Test the UPI payment from the Lifafa app on your phone')));
      return;
    }
    final link = upiLink(vpa: vpa.text, payeeName: payee.text.trim(), amountPaise: 100, note: 'Shagun Lifafa test');
    final ok = await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    if (!mounted) return;
    if (ok) {
      setState(() => launched = true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No UPI app found on this phone')));
    }
  }

  final vpaFocus = FocusNode();
  final payeeFocus = FocusNode();
  bool showErrors = false;

  Future<void> _save() async {
    if (!(isValidVpa(vpa.text) && payee.text.trim().isNotEmpty)) {
      setState(() => showErrors = true);
      (isValidVpa(vpa.text) ? payeeFocus : vpaFocus).requestFocus();
      return;
    }
    final repo = ref.read(repoProvider);
    // Editing the UPI ID clears `tested`, so a new ID must be tested again, and a live page goes
    // offline until it is.
    try {
      await repo.updateEvent(widget.event.id, {
        'vpa': vpa.text.trim().toLowerCase(),
        'payeeName': payee.text.trim(),
        'upiTested': tested,
        if (!tested && widget.event.isLive) 'status': 'draft',
      });
      await repo.publish(widget.event.id);
    } catch (e) {
      if (mounted) TvcFeedback.failed(context, e, action: 'save your UPI ID');
      return;
    }
    if (!mounted) return;
    TvcFeedback.done(context, 'UPI ID saved');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final valid = isValidVpa(vpa.text) && payee.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Your UPI ID')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text(
          'Guests pay straight from their UPI app to this ID. Shagun Lifafa never holds the money.',
          style: TextStyle(color: inkSoft),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('vpa'),
          controller: vpa,
          focusNode: vpaFocus,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          onChanged: (_) => setState(() {
            tested = false;
            launched = false;
          }),
          decoration: InputDecoration(
            labelText: 'UPI ID',
            hintText: 'name@okaxis',
            errorText: (vpa.text.isNotEmpty || showErrors) && !isValidVpa(vpa.text)
                ? (vpa.text.isEmpty ? 'Enter your UPI ID, like name@okaxis' : 'That does not look like a UPI ID')
                : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('payee'),
          controller: payee,
          focusNode: payeeFocus,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Name on the bank account',
            helperText: 'Guests see this name in their UPI app before paying',
            errorText: showErrors && payee.text.trim().isEmpty ? 'Enter the name on the bank account' : null,
          ),
        ),
        const SectionLabel('TEST IT WITH ₹1'),
        const Text(
          'A typo here would send your guests\' money to a stranger. Pay ₹1 to this ID from your own UPI app '
          'and check it reaches your account.',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: valid ? _testPay : null, icon: const Icon(Icons.currency_rupee), label: const Text('Pay ₹1 to this ID')),
        CheckboxListTile(
          key: const Key('tested'),
          contentPadding: EdgeInsets.zero,
          value: tested,
          onChanged: valid && (launched || tested) ? (v) => setState(() => tested = v ?? false) : null,
          title: const Text('The ₹1 arrived in my account'),
        ),
        const SizedBox(height: 16),
        FilledButton(key: const Key('save-upi'), onPressed: _save, child: const Text('Save')),
      ]),
    );
  }
}
