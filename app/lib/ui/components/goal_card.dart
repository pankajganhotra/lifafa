import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import '../../domain/models.dart';
import '../../domain/money.dart';

const goalIconData = {
  'plane': Icons.flight_outlined,
  'home': Icons.home_outlined,
  'sofa': Icons.weekend_outlined,
  'car': Icons.directions_car_outlined,
  'gift': Icons.card_giftcard_outlined,
};

/// One goal: icon, title, a progress bar that fills on first build, and "₹x of ₹y". Shows a
/// "Fully funded" badge once the goal is met. Pass [onTap] to make the card pressable.
class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.goal, this.onTap});

  final Goal goal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tvcOrDefault;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final funded =
        goal.targetPaise > 0 && goal.confirmedPaise >= goal.targetPaise;
    final barColor = funded ? k.positive : scheme.primary;
    final value = goal.pctFunded / 100;
    final bar = tvcReduceMotion(context)
        ? _Bar(value, barColor, scheme.surfaceContainerHigh)
        : TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value),
            duration: k.entrance,
            curve: k.emphasized,
            builder: (_, v, _) =>
                _Bar(v, barColor, scheme.surfaceContainerHigh),
          );
    return Semantics(
      container: true,
      label:
          '${goal.title}, ${formatInr(goal.confirmedPaise)} of ${formatInr(goal.targetPaise)}, ${goal.pctFunded} percent${funded ? ', fully funded' : ''}',
      button: onTap != null,
      child: ExcludeSemantics(
        child: TvcCard(
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: k.borderSm,
                ),
                child: Icon(
                  goalIconData[goal.icon] ?? Icons.card_giftcard_outlined,
                  color: scheme.onSurface,
                ),
              ),
              SizedBox(width: k.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(goal.title, style: text.titleMedium),
                        ),
                        if (funded)
                          Icon(Icons.check_circle, size: 20, color: k.positive),
                      ],
                    ),
                    SizedBox(height: k.sm),
                    bar,
                    SizedBox(height: k.xs),
                    Text(
                      funded
                          ? 'Fully funded · ${formatInr(goal.targetPaise)}'
                          : '${formatInr(goal.confirmedPaise)} of ${formatInr(goal.targetPaise)} · ${goal.pctFunded}%',
                      style: text.bodySmall?.copyWith(
                        color: funded ? k.positive : scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, this.color, this.track);
  final double value;
  final Color color, track;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: LinearProgressIndicator(
      value: value,
      minHeight: 6,
      backgroundColor: track,
      color: color,
    ),
  );
}
