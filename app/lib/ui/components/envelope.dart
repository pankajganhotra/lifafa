import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

/// Where a wishlist stands, drawn on the [Envelope] seal and badge.
enum EnvelopeState { draft, live, ended }

/// The wishlist as an envelope: a flap, a seal with the first letter of the title, and the occasion
/// and status below. Colours come from the theme so it works in light and dark. Fades in on first
/// build unless the system asks for reduced motion.
class Envelope extends StatelessWidget {
  const Envelope({
    super.key,
    required this.title,
    required this.occasion,
    this.date = '',
    this.state = EnvelopeState.draft,
    this.child,
  });

  final String title, occasion, date;
  final EnvelopeState state;

  /// Optional line under the title, e.g. a total or a hint.
  final Widget? child;

  static const _labels = {
    EnvelopeState.draft: 'Draft',
    EnvelopeState.live: 'Live',
    EnvelopeState.ended: 'Ended',
  };

  @override
  Widget build(BuildContext context) {
    final k = context.tvcOrDefault;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final statusColor = switch (state) {
      EnvelopeState.live => k.positive,
      EnvelopeState.ended => scheme.onSurfaceVariant,
      EnvelopeState.draft => scheme.secondary,
    };
    final initial = title.trim().isEmpty
        ? '✉'
        : title.trim().characters.first.toUpperCase();
    final body = Semantics(
      container: true,
      label: '$title, $occasion, ${_labels[state]}',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: k.borderLg,
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: k.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: k.borderLg,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FlapPainter(
                      Color.alphaBlend(scheme.primary.withValues(alpha: .14), scheme.surfaceContainerLow),
                      scheme.outlineVariant,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(k.xl, k.xl, k.xl, k.lg),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: scheme.surfaceContainerLow,
                            width: 2,
                          ),
                        ),
                        child: Text(
                          initial,
                          style: text.titleLarge?.copyWith(
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                      SizedBox(height: k.xl),
                      Text(
                        occasion.toUpperCase(),
                        style: text.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 1.6,
                        ),
                      ),
                      SizedBox(height: k.xs),
                      Text(
                        title.isEmpty ? 'Your names' : title,
                        textAlign: TextAlign.center,
                        style: text.headlineSmall,
                      ),
                      if (date.isNotEmpty)
                        Text(
                          date,
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ?child,
                      SizedBox(height: k.md),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: k.md,
                          vertical: k.xs,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(k.radiusPill),
                        ),
                        child: Text(
                          _labels[state]!,
                          style: text.labelMedium?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (tvcReduceMotion(context)) return body;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: k.entrance,
      curve: k.enter,
      builder: (_, v, w) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 12), child: w),
      ),
      child: body,
    );
  }
}

/// The closed flap: a soft triangle from the top corners to the seal.
class _FlapPainter extends CustomPainter {
  _FlapPainter(this.fill, this.edge);
  final Color fill, edge;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, 56)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_FlapPainter old) => old.fill != fill || old.edge != edge;
}
