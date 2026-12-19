import 'package:flutter/material.dart';
import '../../core/theme/retro_theme.dart';
import '../../core/theme/retro_typography.dart';
import '../../core/theme/material_theme.dart';
import 'retro_icon.dart';

/// Toast / snackbar helper adapting to the active design system.
///
/// **Retro mode**: high-contrast pixel-font bordered snackbar.
/// **Material 3 mode**: standard MD3 snackbar with `inverseSurface` bg,
///   `onInverseSurface` text, 4dp rounded corners, floating behaviour.
class RetroToast {
  RetroToast._();

  static void show(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 2),
    String? icon,
    Color? iconColor,
    Color? textColor,
  }) {
    final isMaterial = Theme.of(context).extension<MaterialThemeTokens>() != null;
    if (isMaterial) {
      _showMd3(context, message,
          duration: duration, icon: icon, iconColor: iconColor, textColor: textColor);
    } else {
      _showRetro(context, message,
          duration: duration, icon: icon, iconColor: iconColor, textColor: textColor);
    }
  }

  // ── Material Design 3 ──────────────────────────────────────────────────────
  static void _showMd3(
    BuildContext context,
    String message, {
    required Duration duration,
    String? icon,
    Color? iconColor,
    Color? textColor,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final messenger = ScaffoldMessenger.of(context);
    final effectiveText = textColor ?? cs.onInverseSurface;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: cs.inverseSurface,
        duration: duration,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        elevation: 6,
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              // In MD3 mode we render the retro icon but tinted with MD3 colours
              RetroIcon(icon, size: 16, color: iconColor ?? cs.inversePrimary),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: effectiveText),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Retro 8-bit arcade ────────────────────────────────────────────────────
  static void _showRetro(
    BuildContext context,
    String message, {
    required Duration duration,
    String? icon,
    Color? iconColor,
    Color? textColor,
  }) {
    final retro = context.retro;
    final theme = Theme.of(context);
    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: theme.brightness == Brightness.dark
            ? retro.cardColor
            : const Color(0xFF1E1A17),
        duration: duration,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: retro.borderColor, width: retro.borderWidth),
          borderRadius: BorderRadius.zero,
        ),
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                RetroIcon(icon, size: 14, color: iconColor ?? theme.colorScheme.primary),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  message.toUpperCase(),
                  style: RetroTypography.pixelBadge(
                    color: textColor ?? Colors.white,
                    fontSize: 9.5,
                  ).copyWith(height: 1.6),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
