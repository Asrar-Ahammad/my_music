import 'package:flutter/material.dart';
import '../../core/theme/retro_theme.dart';
import '../../core/theme/retro_typography.dart';
import '../../core/theme/material_theme.dart';

/// Container adapting to active design system.
///
/// **Retro mode**: chunky 2.5px border, zero elevation, sharp corners.
/// **Material 3 mode**: `Card` with 12dp rounded corners, tonal surface fill,
///   `titleSmall` header text, and a 1dp `outlineVariant` divider.
class RetroCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final Widget? titleTrailing;
  final Color? backgroundColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double borderWidth;
  final double? borderRadius;

  const RetroCard({
    super.key,
    required this.child,
    this.title,
    this.titleTrailing,
    this.backgroundColor,
    this.borderColor,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
    this.borderWidth = 2.5,
    this.borderRadius,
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
    final tt = theme.textTheme;

    Widget body = Padding(padding: padding, child: child);

    if (title != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: tt.titleSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (titleTrailing != null) titleTrailing!,
              ],
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant),
          Padding(padding: padding, child: child),
        ],
      );
    }

    final card = Card(
      color: backgroundColor ?? cs.surfaceContainerHigh,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius ?? context.md3.cornerMedium),
        side: borderColor != null
            ? BorderSide(color: borderColor!, width: 1)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: body,
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius ?? context.md3.cornerMedium),
        child: card,
      );
    }
    return card;
  }

  // ── Retro 8-bit arcade ────────────────────────────────────────────────────
  Widget _buildRetro(BuildContext context) {
    final theme = Theme.of(context);
    final retro = context.retro;

    final bg = backgroundColor ?? theme.cardColor;
    final bColor = borderColor ?? retro.borderColor;
    final effectiveRadius = BorderRadius.circular(borderRadius ?? 0.0);

    Widget body = child;

    if (title != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: retro.cardColor,
              border: Border(
                bottom: BorderSide(color: bColor, width: borderWidth),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: RetroTypography.pixelBadge(
                      color: theme.colorScheme.onSurface,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (titleTrailing != null) titleTrailing!,
              ],
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      );
    } else {
      body = Padding(padding: padding, child: child);
    }

    final container = Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: bColor, width: borderWidth),
        borderRadius: effectiveRadius,
      ),
      child: body,
    );

    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: container,
      );
    }
    return container;
  }
}
