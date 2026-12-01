import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// The printable invite card: occasion, names, date and a QR code. Always drawn on light paper with
/// dark ink, in light and dark mode, because it is exported as an image and printed. Wrap it in a
/// RepaintBoundary to capture it.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.occasion,
    required this.names,
    required this.url,
    this.date = '',
  });

  final String occasion, names, date, url;

  // Paper and ink are fixed on purpose (see above), so they do not follow the theme.
  static const _paper = Color(0xFFFBF7F0);
  static const _ink = Color(0xFF2A1C12);
  static const _soft = Color(0xFF5C4A3C);
  static const _rule = Color(0xFFDCCDB6);
  static const _accent = Color(0xFF9E2A2B);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Invite card for $names. Scan the QR code to send your shagun.',
    // A fixed-size card that is exported as an image: it ignores the user's text scale.
    child: MediaQuery.withNoTextScaling(
      child: ExcludeSemantics(
        child: Container(
          width: 300,
          height: 375,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _paper,
            border: Border.all(color: _rule),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Text(
                occasion.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 2,
                  color: _soft,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                names,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'NotoSerif',
                  fontSize: 24,
                  color: _ink,
                ),
              ),
              if (date.isNotEmpty)
                Text(date, style: const TextStyle(color: _soft)),
              const Spacer(),
              QrImageView(
                data: url,
                size: 170,
                backgroundColor: _paper,
                eyeStyle: const QrEyeStyle(
                  color: _ink,
                  eyeShape: QrEyeShape.square,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  color: _ink,
                  dataModuleShape: QrDataModuleShape.square,
                ),
              ),
              const Spacer(),
              const Text(
                'Scan to send your shagun',
                style: TextStyle(color: _accent, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
