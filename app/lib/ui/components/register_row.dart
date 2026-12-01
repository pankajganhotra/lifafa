import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import '../../domain/models.dart';
import '../../domain/money.dart';

const _channelIcon = {
  'upi': Icons.account_balance_wallet_outlined,
  'cash': Icons.payments_outlined,
  'gift': Icons.card_giftcard_outlined,
};

/// One line of the shagun register: a channel avatar, who it is from, the channel / goal / note, and
/// the amount (or "Gift" for a gift with no value) on the right.
class RegisterRow extends StatelessWidget {
  const RegisterRow({
    super.key,
    required this.entry,
    this.goalTitle,
    this.onTap,
  });

  final Contribution entry;
  final String? goalTitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.tvcOrDefault;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final sub = [
      channels[entry.channel] ?? entry.channel,
      if (goalTitle != null && goalTitle!.isNotEmpty) goalTitle!,
      if (entry.note.isNotEmpty) entry.note,
    ].join(' · ');
    final amount = entry.channel == 'gift' && entry.amountPaise == 0
        ? 'Gift'
        : formatInr(entry.amountPaise);
    return InkWell(
      onTap: onTap,
      borderRadius: k.borderSm,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: k.xs, vertical: k.sm),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: scheme.surfaceContainerHigh,
                foregroundColor: scheme.onSurface,
                child: Icon(
                  _channelIcon[entry.channel] ?? Icons.card_giftcard_outlined,
                  size: 20,
                ),
              ),
              SizedBox(width: k.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.guestName, style: text.titleMedium),
                    Text(
                      sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: k.sm),
              Text(
                amount,
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
