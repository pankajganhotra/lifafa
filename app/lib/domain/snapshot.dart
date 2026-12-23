import 'models.dart';

/// Fields firestore.rules allows in publicSnapshots/<code>. updatedAt is added by the repo.
const snapshotFields = [
  'eventId', 'shareCode', 'title', 'coupleNames', 'type', 'date', 'vpa', 'payeeName', 'status', 'thankYou', 'goals',
  'design', 'inviteMessage', 'families', 'functions', 'rsvpOpen', 'rsvpBy', 'shagunOn',
];

/// The only document guests can read (port of functions/src/snapshot.ts). Never RSVPs, phones, guest names, messages or
/// per-guest amounts; goal totals only when the couple switched them on.
Map<String, dynamic> buildSnapshot(LifafaEvent e, List<Goal> goals) {
  final sorted = [...goals]..sort((a, b) => a.order.compareTo(b.order));
  return {
    'eventId': e.id,
    'shareCode': e.shareCode,
    'title': e.title,
    'coupleNames': e.coupleNames,
    'type': e.type,
    'date': e.date,
    'vpa': e.vpa,
    'payeeName': e.payeeName,
    'status': e.status,
    'thankYou': e.thankYou,
    'design': e.design,
    'inviteMessage': e.inviteMessage,
    'families': e.families,
    'functions': [for (final f in e.functions) f.toMap()],
    'rsvpOpen': e.rsvpOpen,
    'rsvpBy': e.rsvpBy,
    'shagunOn': e.shagunOn,
    'goals': [
      for (final g in sorted)
        {
          'id': g.id,
          'title': g.title,
          'icon': g.icon,
          'pctFunded': g.pctFunded,
          if (e.showTotals) 'confirmedPaise': g.confirmedPaise,
          if (e.showTotals) 'targetPaise': g.targetPaise,
        },
    ],
  };
}

/// confirmedPaise per goal, summed from the register (entries without a goal count toward none).
Map<String, int> totalsByGoal(Iterable<Contribution> entries) {
  final out = <String, int>{};
  for (final c in entries) {
    final id = c.goalId;
    if (id == null) continue;
    out[id] = (out[id] ?? 0) + c.amountPaise;
  }
  return out;
}

/// Share text for WhatsApp: names, date, link. No amounts.
String shareText(LifafaEvent e, String url) {
  final occasion = eventTypes[e.type] ?? 'celebration';
  final when = e.date.isEmpty ? '' : ' on ${longDate(e.date)}';
  final who = e.coupleNames.isEmpty ? e.title : e.coupleNames;
  // With an invitation the link is an invite first; goals and shagun are on the same page.
  if (e.functions.isNotEmpty || !e.shagunOn) {
    return 'You are invited to $who\'s ${occasion.toLowerCase()}$when. Open the invitation and tell us if you can come: $url';
  }
  return 'You are part of $who\'s ${occasion.toLowerCase()}$when. '
      'Instead of a gift, you can add your shagun to what we are saving for: $url';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2027-02-14" → "14 Feb 2027".
String longDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}
