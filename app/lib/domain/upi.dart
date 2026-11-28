// UPI deep links: the payer's own UPI app pays the couple directly; nothing passes through us.
// Same rules as web/lib/upi.ts.
final _vpa = RegExp(r'^[a-z0-9._-]{2,50}@[a-z][a-z0-9.-]{1,30}$', caseSensitive: false);

bool isValidVpa(String vpa) => _vpa.hasMatch(vpa.trim());

String upiLink({required String vpa, required String payeeName, required int amountPaise, required String note}) {
  if (!isValidVpa(vpa)) throw ArgumentError('Invalid UPI ID');
  final am = (amountPaise / 100).toStringAsFixed(2);
  final tn = note.length > 50 ? note.substring(0, 50) : note;
  final e = Uri.encodeComponent;
  return 'upi://pay?pa=${e(vpa.trim())}&pn=${e(payeeName)}&am=$am&tn=${e(tn)}&cu=INR';
}
