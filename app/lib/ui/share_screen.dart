import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/models.dart';
import '../domain/share_code.dart';
import '../domain/snapshot.dart';
import 'theme.dart';

class ShareScreen extends StatefulWidget {
  const ShareScreen({super.key, required this.event});
  final LifafaEvent event;
  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  final cardKey = GlobalKey();

  /// The QR card as a PNG (rendered at 3x of a 360×450 card = 1080×1350, Instagram/WhatsApp portrait).
  Future<void> _shareCard() async {
    final boundary = cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png', name: 'shagun-lifafa.png')],
      fileNameOverrides: const ['shagun-lifafa.png'],
      text: shareUrl(widget.event.shareCode),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final url = shareUrl(e.shareCode);
    if (!e.isLive) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('Go live from the Wishlist tab first. Until then, the link shows guests nothing.',
              key: Key('share-locked'), textAlign: TextAlign.center, style: TextStyle(color: inkSoft, fontSize: 16)),
        ),
      );
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Center(
        child: RepaintBoundary(
          key: cardKey,
          child: Container(
            width: 300,
            height: 375,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: card, border: Border.all(color: rule), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Text(eventTypes[e.type]?.toUpperCase() ?? '', style: const TextStyle(fontSize: 11, letterSpacing: 2, color: inkSoft)),
              const SizedBox(height: 6),
              Text(e.coupleNames, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'serif', fontSize: 24, color: ink)),
              if (e.date.isNotEmpty) Text(longDate(e.date), style: const TextStyle(color: inkSoft)),
              const Spacer(),
              QrImageView(data: url, size: 170, backgroundColor: card, eyeStyle: const QrEyeStyle(color: ink, eyeShape: QrEyeShape.square),
                  dataModuleStyle: const QrDataModuleStyle(color: ink, dataModuleShape: QrDataModuleShape.square)),
              const Spacer(),
              const Text('Scan to send your shagun', style: TextStyle(color: accent, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 20),
      SelectableText(url, key: const Key('share-url'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => SharePlus.instance.share(ShareParams(text: shareText(e, url))),
        icon: const Icon(Icons.send_outlined),
        label: const Text('Share the invite'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _shareCard, icon: const Icon(Icons.qr_code_2), label: const Text('Share the QR card')),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: url));
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied')));
        },
        icon: const Icon(Icons.link),
        label: const Text('Copy link'),
      ),
      const SizedBox(height: 16),
      const Text('Print the QR card for the gift table. Guests scan it and pay you by UPI.', textAlign: TextAlign.center, style: TextStyle(color: inkSoft)),
    ]);
  }
}
