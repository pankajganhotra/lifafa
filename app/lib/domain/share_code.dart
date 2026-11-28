import 'dart:math';

// Crockford base32: no I, L, O or U, so codes read aloud or typed from a card don't get confused.
const shareCodeAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const shareCodeLength = 9;
const guestOrigin = 'https://www.thevibecoder.co.in/lifafa';

final _rng = Random.secure();

String newShareCode([Random? rng]) {
  final r = rng ?? _rng;
  return List.generate(shareCodeLength, (_) => shareCodeAlphabet[r.nextInt(shareCodeAlphabet.length)]).join();
}

Future<String> uniqueShareCode(Future<bool> Function(String code) isTaken, {String Function()? gen}) async {
  final g = gen ?? newShareCode;
  for (var i = 0; i < 8; i++) {
    final code = g();
    if (!await isTaken(code)) return code;
  }
  throw StateError('Could not find a free share code');
}

String shareUrl(String code) => '$guestOrigin/$code';
