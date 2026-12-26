import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lifafa/domain/guests.dart';
import 'package:lifafa/domain/models.dart';
import 'package:lifafa/domain/money.dart';
import 'package:lifafa/domain/share_code.dart';
import 'package:lifafa/domain/snapshot.dart';
import 'package:lifafa/domain/upi.dart';

void main() {
  group('money', () {
    test('parses rupees with Indian grouping into paise', () {
      expect(parseRupeesToPaise('501'), 50100);
      expect(parseRupeesToPaise('1,10,000'), 11000000);
      expect(parseRupeesToPaise(' 1100.5 '), 110050);
    });
    test('rejects zero, negatives, too large and 3 decimals', () {
      for (final bad in ['0', '-5', '500001', '1.234', 'abc', '']) {
        expect(() => parseRupeesToPaise(bad), throwsA(isA<MoneyError>()), reason: bad);
      }
    });
    test('targets use their own bounds', () {
      expect(() => parseRupeesToPaise('4999', min: minTargetPaise, max: maxTargetPaise), throwsA(isA<MoneyError>()));
      expect(parseRupeesToPaise('50,00,000', min: minTargetPaise, max: maxTargetPaise), 500000000);
    });
    test('formats with Indian grouping', () {
      expect(formatInr(11000000), '₹1,10,000');
      expect(formatInr(50100), '₹501');
      expect(formatInr(50150), '₹501.50');
      expect(formatInr(1234567800), '₹1,23,45,678');
      expect(formatInr(0), '₹0');
    });
  });

  group('upi', () {
    test('validates handles', () {
      expect(isValidVpa('aisha.k@okaxis'), isTrue);
      expect(isValidVpa('9876543210@ybl'), isTrue);
      expect(isValidVpa('no-at-sign'), isFalse);
      expect(isValidVpa('a@b'), isFalse);
      expect(isValidVpa('two@@at'), isFalse);
    });
    test('builds the exact link', () {
      expect(
        upiLink(vpa: 'aisha.k@okaxis', payeeName: 'Aisha Khan', amountPaise: 110000, note: 'Shagun from Rohit'),
        'upi://pay?pa=aisha.k%40okaxis&pn=Aisha%20Khan&am=1100.00&tn=Shagun%20from%20Rohit&cu=INR',
      );
    });
    test('note is cut to 50 chars', () {
      final link = upiLink(vpa: 'a.b@okaxis', payeeName: 'A', amountPaise: 100, note: 'x' * 80);
      expect(Uri.decodeComponent(RegExp(r'tn=([^&]*)').firstMatch(link)!.group(1)!), 'x' * 50);
    });
  });

  group('share code', () {
    test('9 Crockford chars', () {
      for (var i = 0; i < 200; i++) {
        final c = newShareCode(Random(i));
        expect(c, matches(RegExp(r'^[0-9A-HJKMNP-TV-Z]{9}$')));
      }
    });
    test('retries on collision', () async {
      final codes = ['AAAAAAAAA', 'BBBBBBBBB'].iterator;
      final got = await uniqueShareCode((c) async => c == 'AAAAAAAAA', gen: () => (codes..moveNext()).current);
      expect(got, 'BBBBBBBBB');
    });
    test('gives up after 8 tries', () {
      expect(uniqueShareCode((_) async => true), throwsStateError);
    });
  });

  group('snapshot', () {
    LifafaEvent ev({bool totals = false}) => LifafaEvent(
        id: 'e1', ownerUid: 'u1', shareCode: 'ABCDEFGH1', status: 'live', title: 'Aisha & Kabir',
        coupleNames: 'Aisha & Kabir', date: '2027-02-14', vpa: 'a.k@okaxis', payeeName: 'Aisha Khan', showTotals: totals);
    final goals = [
      Goal(id: 'g2', title: 'Sofa', icon: 'sofa', order: 1, targetPaise: 1000000, confirmedPaise: 1500000),
      Goal(id: 'g1', title: 'Honeymoon', icon: 'plane', order: 0, targetPaise: 3000000, confirmedPaise: 999999),
    ];

    test('only whitelisted fields, sorted, pct floored and capped', () {
      final s = buildSnapshot(ev(), goals);
      expect(s.keys.toSet(), snapshotFields.toSet());
      final g = s['goals'] as List;
      expect(g.map((x) => x['id']), ['g1', 'g2']);
      expect(g[0]['pctFunded'], 33);
      expect(g[1]['pctFunded'], 100);
      expect((g[0] as Map).keys.toSet(), {'id', 'title', 'icon', 'pctFunded'});
    });
    test('invite fields default to the legacy shape and carry no guest data', () {
      final s = buildSnapshot(ev(), goals);
      expect([s['design'], s['functions'], s['rsvpOpen'], s['shagunOn']], ['', isEmpty, true, true]);
      final e = LifafaEvent(
          id: 'e1', ownerUid: 'u1', shareCode: 'ABCDEFGH1', design: 'peacock', shagunOn: false,
          functions: const [EventFunction(id: 'f1', name: 'Sangeet', date: '2027-02-12', time: '20:00')]);
      final j = buildSnapshot(e, goals);
      expect(j['design'], 'peacock');
      expect(j['shagunOn'], false);
      expect((j['functions'] as List).single['name'], 'Sangeet');
      expect(j.keys.toSet(), snapshotFields.toSet());
    });
    test('totals only when switched on', () {
      final g = (buildSnapshot(ev(totals: true), goals)['goals'] as List)[0] as Map;
      expect(g['confirmedPaise'], 999999);
      expect(g['targetPaise'], 3000000);
    });
    test('register totals per goal', () {
      final at = DateTime(2027);
      expect(
        totalsByGoal([
          Contribution(id: '1', guestName: 'R', channel: 'upi', amountPaise: 110000, goalId: 'g1', receivedAt: at),
          Contribution(id: '2', guestName: 'S', channel: 'cash', amountPaise: 50100, goalId: 'g1', receivedAt: at),
          Contribution(id: '3', guestName: 'T', channel: 'gift', amountPaise: 0, receivedAt: at),
        ]),
        {'g1': 160100},
      );
    });
    test('share text has names, date and link but no amounts', () {
      final t = shareText(ev(), shareUrl('ABCDEFGH1'));
      expect(t, contains('Aisha & Kabir'));
      expect(t, contains('14 Feb 2027'));
      expect(t, contains('https://www.thevibecoder.co.in/lifafa/ABCDEFGH1'));
      expect(t, isNot(contains('₹')));
    });
  });

  group('guest list', () {
    Rsvp r(String n, Map<String, int> m, int day, {String note = ''}) =>
        Rsvp(guestName: n, replies: m, note: note, createdAt: DateTime(2026, 12, day));
    test('households skip "cannot come" and count in arrival order', () {
      final rows = [r('B', {'f1': 2}, 3), r('A', {'f1': 1, 'f2': 3}, 2), r('C', {'f1': 0}, 1)];
      expect(householdsOf(rows).map((e) => e.guestName), ['A', 'B']);
      expect(householdCounts(rows), {'f1': 2, 'f2': 1});
    });
    test('search matches name, phone and note', () {
      final g = Rsvp(guestName: 'Ravi Shah', phone: '98123', note: 'veg', createdAt: DateTime(2026));
      expect(matchesSearch(g, 'ravi'), isTrue);
      expect(matchesSearch(g, '981'), isTrue);
      expect(matchesSearch(g, 'VEG'), isTrue);
      expect(matchesSearch(g, 'zoya'), isFalse);
    });
    test('CSV has a column per function and escapes commas, quotes and formulas', () {
      final csv = guestsCsv(
        [const EventFunction(id: 'f1', name: 'Haldi'), const EventFunction(id: 'f2', name: 'Wedding')],
        [r('Shah, Ravi', {'f1': 2}, 1, note: '=HYPERLINK("x")')],
      );
      final lines = csv.replaceFirst('\uFEFF', '').trim().split('\n');
      expect(lines[0], 'Name,Phone,Haldi,Wedding,Note');
      expect(lines[1], '"Shah, Ravi",,2,0,"\'=HYPERLINK(""x"")"');
    });
    test('share text follows the spec', () {
      final e = LifafaEvent(id: 'e', ownerUid: 'u', shareCode: 'X', coupleNames: 'Aisha & Kabir', date: '2027-02-14');
      expect(shareText(e, 'https://u'), 'Aisha & Kabir invite you to their wedding on 14 Feb 2027. Invite, RSVP and shagun: https://u');
    });
  });
}
