import 'package:flutter/material.dart';
import '../../core/theme/retro_theme.dart';
import '../../core/theme/retro_typography.dart';
import '../../core/theme/material_theme.dart';

/// Tag/badge component adapting to the active design system.
///
/// **Retro mode**: pixel font, 1.5px border, sharp corners.
/// **Material 3 mode**: `Chip`-style with `secondaryContainer` bg, 4dp corners,
///   `labelSmall` typography, no border by default.
class RetroBadge extends StatelessWidget {
  final String text;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? borderColor;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final Widget? icon;

  const RetroBadge({
    super.key,
    required this.text,
    this.icon,
    this.backgroundColor,
    this.textColor,
    this.borderColor,
    this.fontSize = 8.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
  });

  @override
  Widget build(BuildContext context) {
    final isMaterial = Theme.of(context).extension<MaterialThemeTokens>() != null;
    if (isMaterial) return _buildMd3(context);
    return _buildRetro(context);
  }

  // ── Material Design 3 ──────────────────────────────────────────────────────
  Widget _buildMd3(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final bg = backgroundColor ?? cs.secondaryContainer;
    final isBgLight = bg.computeLuminance() > 0.4;
    final txt = textColor ??
        (isBgLight ? cs.onSecondaryContainer : cs.onSecondaryContainer);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(context.md3.cornerExtraSmall),
      ),
      child: icon == null
          ? Text(
              text,
              style: theme.textTheme.labelSmall?.copyWith(
                color: txt,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                IconTheme(data: IconThemeData(color: txt, size: 12), child: icon!),
                const SizedBox(width: 4),
                Text(
                  text,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: txt,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
    );
  }

  // ── Retro 8-bit arcade ────────────────────────────────────────────────────
  Widget _buildRetro(BuildContext context) {
    final retro = context.retro;

    final bg = backgroundColor ?? retro.cardColor;
    final isBgLight = bg.computeLuminance() > 0.4;
    Color txt;
    if (textColor != null) {
      if (textColor!.computeLuminance() > 0.8 && isBgLight) {
        txt = const Color(0xFF0F0E0E);
      } else if (textColor!.computeLuminance() < 0.2 && !isBgLight) {
        txt = Theme.of(context).colorScheme.onSurface;
      } else {
        txt = textColor!;
      }
    } else {
      txt = isBgLight ? const Color(0xFF0F0E0E) : Theme.of(context).colorScheme.onSurface;
    }
    final bColor = borderColor ??
        (isBgLight ? const Color(0xFF222222) : retro.borderColor);

    final badgeStyle = RetroTypography.pixelBadge(color: txt, fontSize: fontSize);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: bColor, width: 1.5),
        borderRadius: BorderRadius.zero,
      ),
      child: icon == null
          ? Text(text, style: badgeStyle)
          : Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                icon!,
                const SizedBox(width: 4),
                Text(text, style: badgeStyle),
              ],
            ),
    );
  }
}
