import 'models.dart';

/// Free plan: the first 30 households (families that said yes to at least one function).
const freeHouseholds = 30;

/// Households (any count above 0), oldest reply first: the 31st to arrive is the first one locked.
List<Rsvp> householdsOf(Iterable<Rsvp> latest) =>
    [for (final r in latest) if (r.replies.values.any((n) => n > 0)) r]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

/// Households saying yes to each function (function id -> households).
Map<String, int> householdCounts(Iterable<Rsvp> latest) {
  final out = <String, int>{};
  for (final r in latest) {
    r.replies.forEach((f, n) {
      if (n > 0) out[f] = (out[f] ?? 0) + 1;
    });
  }
  return out;
}

/// Case-insensitive match on name, phone or note.
bool matchesSearch(Rsvp r, String q) {
  final s = q.trim().toLowerCase();
  return s.isEmpty || '${r.guestName} ${r.phone} ${r.note}'.toLowerCase().contains(s);
}

String _cell(String v) {
  // A leading = + - @ would run as a formula in Excel or Sheets.
  final safe = RegExp(r'^[=+\-@]').hasMatch(v) ? "'$v" : v;
  return RegExp(r'[",\n\r]').hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
}

/// One row per guest: name, phone, the head count for each function, note.
String guestsCsv(List<EventFunction> functions, Iterable<Rsvp> rows) {
  final b = StringBuffer('﻿')..writeln(['Name', 'Phone', for (final f in functions) f.name, 'Note'].map(_cell).join(','));
  for (final r in rows) {
    b.writeln([r.guestName, r.phone, for (final f in functions) '${r.replies[f.id] ?? 0}', r.note].map(_cell).join(','));
  }
  return b.toString();
}
