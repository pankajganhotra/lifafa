// All money is integer paise (same rules as functions/src/money.ts).
const minPaise = 100;
const maxGiftPaise = 500000 * 100;
const minTargetPaise = 5000 * 100;
const maxTargetPaise = 5000000 * 100;

class MoneyError implements Exception {
  MoneyError(this.message);
  final String message;
  @override
  String toString() => message;
}

final _amount = RegExp(r'^\d+(\.\d{1,2})?$');

/// "1,10,000" or "1100.50" → paise. Throws [MoneyError] with a message for the form.
int parseRupeesToPaise(String input, {int min = minPaise, int max = maxGiftPaise}) {
  final s = input.trim().replaceAll(',', '');
  if (!_amount.hasMatch(s)) throw MoneyError('Enter an amount in rupees, like 1100 or 1100.50');
  final parts = s.split('.');
  final frac = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
  final paise = int.parse(parts[0]) * 100 + int.parse(frac);
  if (paise < min) throw MoneyError('The amount must be at least ${formatInr(min)}');
  if (paise > max) throw MoneyError('The amount can be at most ${formatInr(max)}');
  return paise;
}

/// Indian grouping: 11000000 paise → ₹1,10,000; 50150 → ₹501.50.
String formatInr(int paise) {
  final neg = paise < 0;
  final p = paise.abs();
  final rupees = (p ~/ 100).toString();
  final rest = p % 100;
  String grouped;
  if (rupees.length <= 3) {
    grouped = rupees;
  } else {
    final head = rupees.substring(0, rupees.length - 3);
    final last3 = rupees.substring(rupees.length - 3);
    final buf = StringBuffer();
    for (var i = 0; i < head.length; i++) {
      if (i > 0 && (head.length - i) % 2 == 0) buf.write(',');
      buf.write(head[i]);
    }
    grouped = '$buf,$last3';
  }
  final fraction = rest == 0 ? '' : '.${rest.toString().padLeft(2, '0')}';
  return '${neg ? '-' : ''}₹$grouped$fraction';
}
