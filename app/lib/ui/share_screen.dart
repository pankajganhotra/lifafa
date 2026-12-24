import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tvc_core/tvc_core.dart';

import '../domain/models.dart';
import '../domain/share_code.dart';
import '../domain/snapshot.dart';
import 'components/share_card.dart';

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
    final k = context.tvcOrDefault;
    final scheme = Theme.of(context).colorScheme;
    if (!e.isLive) {
      return const TvcEmptyState(
        key: Key('share-locked'),
        illustration: Icon(Icons.lock_outline, size: 56),
        title: 'Not live yet',
        body: 'Go live from the Wishlist tab first. Until then, the link shows guests nothing.',
      );
    }
    return ListView(padding: EdgeInsets.all(k.lg), children: [
      Center(
        child: RepaintBoundary(
          key: cardKey,
          child: ShareCard(occasion: eventTypes[e.type] ?? '', names: e.coupleNames, date: e.date.isEmpty ? '' : longDate(e.date), url: url),
        ),
      ),
      SizedBox(height: k.xl),
      SelectableText(url, key: const Key('share-url'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
      SizedBox(height: k.lg),
      // Native share sheets are not reliable in browsers; on web, Copy link below is the way to share.
      if (!kIsWeb) ...[
        TvcPillButton(
          label: 'Share the invite',
          icon: Icons.send_outlined,
          onPressed: () => SharePlus.instance.share(ShareParams(text: shareText(e, url))),
        ),
        SizedBox(height: k.sm),
        OutlinedButton.icon(onPressed: _shareCard, icon: const Icon(Icons.qr_code_2), label: const Text('Share the QR card')),
        SizedBox(height: k.sm),
      ],
      OutlinedButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: url));
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied')));
        },
        icon: const Icon(Icons.link),
        label: const Text('Copy link'),
      ),
      SizedBox(height: k.lg),
      Text(e.shagunOn ? 'Print the QR card for the gift table. Guests scan it and pay you by UPI.' : 'Guests can also scan the QR card to open your invitation.', textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
    ]);
  }
}
