import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Bordered payment-method list (cash, card, Valu) — same UI on plan and activity checkout.
class CheckoutPaymentMethods extends StatelessWidget {
  const CheckoutPaymentMethods({
    super.key,
    required this.isDark,
    required this.textColor,
    required this.payWithCard,
    required this.onSelectCard,
    required this.onSelectCash,
    this.cardEnabled = true,
    this.cardDisabledSubtitle,
  });

  final bool isDark;
  final Color textColor;
  final bool payWithCard;
  final VoidCallback onSelectCard;
  final VoidCallback onSelectCash;
  final bool cardEnabled;
  final String? cardDisabledSubtitle;

  @override
  Widget build(BuildContext context) {
    final borderColor =
        isDark ? Colors.grey.shade700 : Colors.grey.shade300;
    final dividerColor =
        isDark ? Colors.grey.shade800 : Colors.grey.shade200;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        children: [
          CheckoutPaymentMethodRow(
            title: 'Pay Cash',
            selected: !payWithCard,
            textColor: textColor,
            isDark: isDark,
            onTap: onSelectCash,
          ),
          Divider(height: 1, thickness: 1, color: dividerColor),
          CheckoutPaymentMethodRow(
            title: 'Pay with Card',
            selected: payWithCard,
            enabled: cardEnabled,
            subtitle: cardEnabled ? null : cardDisabledSubtitle,
            textColor: textColor,
            isDark: isDark,
            onTap: onSelectCard,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/visa-logo',
                  height: 14,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 8),
                Image.asset(
                  'assets/mastercard-logo.png',
                  height: 18,
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: dividerColor),
          CheckoutPaymentMethodRow(
            title: 'Pay with Valu',
            titleBadge: '(soon)',
            subtitle: 'Pay in 4 payments at 0% interest.',
            selected: false,
            enabled: false,
            textColor: textColor,
            isDark: isDark,
            onTap: () {},
            trailing: Image.asset(
              'assets/valu-logo',
              height: 18,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }
}

class CheckoutPaymentMethodRow extends StatelessWidget {
  const CheckoutPaymentMethodRow({
    super.key,
    required this.title,
    this.titleBadge,
    this.subtitle,
    required this.selected,
    this.enabled = true,
    required this.textColor,
    required this.isDark,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String? titleBadge;
  final String? subtitle;
  final bool selected;
  final bool enabled;
  final Color textColor;
  final bool isDark;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final radioBorder =
        isDark ? Colors.grey.shade500 : Colors.grey.shade400;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final effectiveTextColor = enabled
        ? textColor
        : textColor.withValues(alpha: isDark ? 0.38 : 0.42);
    final effectiveSubColor = enabled
        ? sub
        : sub.withValues(alpha: isDark ? 0.38 : 0.42);
    final effectiveRadioBorder = enabled
        ? radioBorder
        : radioBorder.withValues(alpha: isDark ? 0.45 : 0.55);
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            crossAxisAlignment: hasSubtitle
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.only(top: hasSubtitle ? 1 : 0),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected && enabled ? innGreen : Colors.transparent,
                      border: selected && enabled
                          ? null
                          : Border.all(color: effectiveRadioBorder, width: 1.5),
                    ),
                    child: selected && enabled
                        ? Center(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: hasSubtitle
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: effectiveTextColor,
                                  ),
                                ),
                              ),
                              if (titleBadge != null &&
                                  titleBadge!.trim().isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Text(
                                  titleBadge!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: effectiveSubColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: effectiveSubColor,
                              height: 1.3,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: effectiveTextColor,
                        ),
                      ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                Padding(
                  padding: EdgeInsets.only(top: hasSubtitle ? 1 : 0),
                  child: Opacity(
                    opacity: enabled ? 1 : (isDark ? 0.38 : 0.42),
                    child: trailing!,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Total row (+ optional split line for hosted plans).
class CheckoutPriceSummary extends StatelessWidget {
  const CheckoutPriceSummary({
    super.key,
    required this.totalLabel,
    required this.total,
    required this.isDark,
    required this.textColor,
    required this.sub,
    this.host,
    this.invitedFriends = const [],
    this.participantCount = 1,
    this.sharePerPerson,
  });

  final String totalLabel;
  final double total;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final AppUser? host;
  final List<AppUser> invitedFriends;
  final int participantCount;
  final double? sharePerPerson;

  @override
  Widget build(BuildContext context) {
    final showSplit = invitedFriends.isNotEmpty && host != null;
    final participantPhotos = showSplit
        ? <String?>[
            host!.profilePhotoUrl,
            ...invitedFriends.map((f) => f.profilePhotoUrl),
          ]
        : <String?>[];
    final totalParticipants = participantPhotos.length;
    final displayCount =
        showSplit ? (totalParticipants > 3 ? 3 : totalParticipants) : 0;
    final overflow = showSplit ? totalParticipants - displayCount : 0;
    final ringColor = Theme.of(context).scaffoldBackgroundColor;
    final perPerson = sharePerPerson ??
        (participantCount > 0 ? total / participantCount : total);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                totalLabel,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
            Text(
              '${total.toStringAsFixed(0)} EGP',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
        if (showSplit) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                height: 28,
                width: (displayCount - 1) * 20.0 + 28,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: List.generate(displayCount, (index) {
                    return Positioned(
                      left: index * 20.0,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: ringColor, width: 2),
                        ),
                        child: InnProfilePhoto(
                          profilePhotoUrl: participantPhotos[index],
                          radius: 14,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 10),
              if (overflow > 0) ...[
                Text(
                  '+$overflow',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: sub,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  'Split among $participantCount · ${perPerson.toStringAsFixed(0)} EGP each',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: sub,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Haptic + callback wrapper used by checkout screens.
void checkoutSelectPayment({
  required VoidCallback onSelected,
}) {
  HapticFeedback.mediumImpact();
  onSelected();
}
