import 'package:cloud_firestore/cloud_firestore.dart';

const eventTypes = <String, String>{
  'wedding': 'Wedding',
  'reception': 'Reception',
  'housewarming': 'Griha pravesh',
  'baby_shower': 'Baby shower',
  'birthday': 'Birthday',
};

/// Goal icons the guest page can draw (web/app/goal-icon.tsx).
const goalIcons = <String, String>{
  'plane': 'Travel',
  'home': 'Home',
  'sofa': 'Furniture',
  'car': 'Car',
  'gift': 'Something else',
};

const channels = <String, String>{'upi': 'UPI', 'cash': 'Cash', 'gift': 'Gift'};

/// One function of the wedding (Haldi, Sangeet...). `date` is YYYY-MM-DD, `time` HH:mm.
class EventFunction {
  const EventFunction({required this.id, required this.name, this.date = '', this.time = '', this.venue = '', this.mapsUrl = ''});

  final String id, name, date, time, venue, mapsUrl;

  factory EventFunction.fromMap(Map<String, dynamic> m) => EventFunction(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        date: m['date'] as String? ?? '',
        time: m['time'] as String? ?? '',
        venue: m['venue'] as String? ?? '',
        mapsUrl: m['mapsUrl'] as String? ?? '',
      );

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'date': date, 'time': time, 'venue': venue, 'mapsUrl': mapsUrl};
}

/// Invite templates the guest page can render.
const inviteDesigns = ['marigold', 'ivory', 'peacock', 'minimal'];

class LifafaEvent {
  LifafaEvent({
    required this.id,
    required this.ownerUid,
    this.coHostUids = const [],
    required this.shareCode,
    this.status = 'draft',
    this.type = 'wedding',
    this.title = '',
    this.coupleNames = '',
    this.date = '',
    this.vpa = '',
    this.payeeName = '',
    this.showTotals = false,
    this.thankYou = '',
    this.upiTested = false,
    this.design = '',
    this.inviteMessage = '',
    this.families = '',
    this.functions = const [],
    this.rsvpOpen = true,
    this.rsvpBy = '',
    this.shagunOn = true,
  });

  final String id, ownerUid, shareCode, status, type, title, coupleNames, date, vpa, payeeName, thankYou, design, inviteMessage, families, rsvpBy;
  final List<String> coHostUids;
  final List<EventFunction> functions;
  final bool showTotals, upiTested, rsvpOpen, shagunOn;

  bool get isLive => status == 'live';

  factory LifafaEvent.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return LifafaEvent(
      id: d.id,
      ownerUid: m['ownerUid'] as String? ?? '',
      coHostUids: List<String>.from(m['coHostUids'] as List? ?? const []),
      shareCode: m['shareCode'] as String? ?? '',
      status: m['status'] as String? ?? 'draft',
      type: m['type'] as String? ?? 'wedding',
      title: m['title'] as String? ?? '',
      coupleNames: m['coupleNames'] as String? ?? '',
      date: m['date'] as String? ?? '',
      vpa: m['vpa'] as String? ?? '',
      payeeName: m['payeeName'] as String? ?? '',
      showTotals: m['showTotals'] as bool? ?? false,
      thankYou: m['thankYou'] as String? ?? '',
      upiTested: m['upiTested'] as bool? ?? false,
      design: m['design'] as String? ?? '',
      inviteMessage: m['inviteMessage'] as String? ?? '',
      families: m['families'] as String? ?? '',
      functions: [
        for (final f in m['functions'] as List? ?? const []) EventFunction.fromMap(Map<String, dynamic>.from(f as Map)),
      ],
      rsvpOpen: m['rsvpOpen'] as bool? ?? true,
      rsvpBy: m['rsvpBy'] as String? ?? '',
      shagunOn: m['shagunOn'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'ownerUid': ownerUid,
        'coHostUids': coHostUids,
        'shareCode': shareCode,
        'status': status,
        'type': type,
        'title': title,
        'coupleNames': coupleNames,
        'date': date,
        'vpa': vpa,
        'payeeName': payeeName,
        'showTotals': showTotals,
        'thankYou': thankYou,
        'upiTested': upiTested,
        'design': design,
        'inviteMessage': inviteMessage,
        'families': families,
        'functions': [for (final f in functions) f.toMap()],
        'rsvpOpen': rsvpOpen,
        'rsvpBy': rsvpBy,
        'shagunOn': shagunOn,
      };
}

class Goal {
  Goal({required this.id, required this.title, this.icon = 'gift', this.order = 0, required this.targetPaise, this.confirmedPaise = 0});

  final String id, title, icon;
  final int order, targetPaise, confirmedPaise;

  int get pctFunded => targetPaise > 0 ? ((confirmedPaise * 100) ~/ targetPaise).clamp(0, 100) : 0;

  factory Goal.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Goal(
      id: d.id,
      title: m['title'] as String? ?? '',
      icon: m['icon'] as String? ?? 'gift',
      order: (m['order'] as num?)?.toInt() ?? 0,
      targetPaise: (m['targetPaise'] as num?)?.toInt() ?? 0,
      confirmedPaise: (m['confirmedPaise'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() =>
      {'title': title, 'icon': icon, 'order': order, 'targetPaise': targetPaise, 'confirmedPaise': confirmedPaise};
}

/// One line of the shagun register, entered by the couple or a co-host.
class Contribution {
  Contribution({
    required this.id,
    required this.guestName,
    required this.channel,
    required this.amountPaise,
    this.goalId,
    this.note = '',
    required this.receivedAt,
  });

  final String id, guestName, channel, note;
  final String? goalId;
  final int amountPaise;
  final DateTime receivedAt;

  factory Contribution.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    final at = m['receivedAt'];
    return Contribution(
      id: d.id,
      guestName: m['guestName'] as String? ?? '',
      channel: m['channel'] as String? ?? 'upi',
      amountPaise: (m['amountPaise'] as num?)?.toInt() ?? 0,
      goalId: m['goalId'] as String?,
      note: m['note'] as String? ?? '',
      receivedAt: at is Timestamp ? at.toDate() : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toMap() => {
        'guestName': guestName,
        'channel': channel,
        'amountPaise': amountPaise,
        'goalId': goalId,
        'note': note,
        'receivedAt': Timestamp.fromDate(receivedAt),
      };
}

/// A guest's "I've paid" claim (`events/<id>/claims`). Pending until the couple confirms (-> a register entry) or
/// denies (deleted). It never counts toward a goal on its own.
class Claim {
  Claim({required this.id, required this.guestName, required this.amountPaise, this.goalId, this.note = '', required this.createdAt});

  final String id, guestName, note;
  final String? goalId;
  final int amountPaise;
  final DateTime createdAt;

  factory Claim.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    final at = m['createdAt'];
    return Claim(
      id: d.id,
      guestName: m['guestName'] as String? ?? '',
      amountPaise: (m['amountPaise'] as num?)?.toInt() ?? 0,
      goalId: m['goalId'] as String?,
      note: m['note'] as String? ?? '',
      // A just-written claim has a null server timestamp until the server acknowledges it.
      createdAt: at is Timestamp ? at.toDate() : DateTime.now(),
    );
  }

  Contribution toContribution() => Contribution(
      id: '', guestName: guestName, channel: 'upi', amountPaise: amountPaise, goalId: goalId, note: note, receivedAt: createdAt);
}
