import 'package:flutter/material.dart';
import '../../core/theme/retro_theme.dart';
import '../../core/theme/retro_typography.dart';
import '../../core/theme/material_theme.dart';
import 'retro_icon.dart';

/// Volume slider adapting to the active theme:
/// - **Material 3**: Expressive MD3 tonal volume control with smooth slider and rounded mute button.
/// - **Retro mode**: 8-bit chunky volume bar with pixel borders and mono percentage text.
class RetroVolumeSlider extends StatefulWidget {
  final double volume; // 0.0 to 1.0
  final ValueChanged<double> onVolumeChanged;
  final Color? activeColor;
  final Color? inactiveColor;

  const RetroVolumeSlider({
    super.key,
    required this.volume,
    required this.onVolumeChanged,
    this.activeColor,
    this.inactiveColor,
  });

  @override
  State<RetroVolumeSlider> createState() => _RetroVolumeSliderState();
}

class _RetroVolumeSliderState extends State<RetroVolumeSlider> {
  double _lastNonZeroVolume = 0.8;

  void _toggleMute() {
    if (widget.volume > 0.0) {
      _lastNonZeroVolume = widget.volume;
      widget.onVolumeChanged(0.0);
    } else {
      widget.onVolumeChanged(_lastNonZeroVolume > 0.05 ? _lastNonZeroVolume : 0.8);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMd3 = Theme.of(context).extension<MaterialThemeTokens>() != null;

    final actColor = widget.activeColor ?? theme.colorScheme.primary;
    final clampedVolume = widget.volume.clamp(0.0, 1.0);
    final isMuted = clampedVolume <= 0.001;

    if (isMd3) {
      final inactColor = widget.inactiveColor ?? theme.colorScheme.surfaceContainerHighest;

      return Row(
        children: [
          // Mute / Speaker Icon Button (MD3 circular tonal button)
          InkWell(
            onTap: _toggleMute,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isMuted
                    ? theme.colorScheme.errorContainer
                    : theme.colorScheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: RetroIcon(
                isMuted ? 'volume_mute' : 'volume',
                size: 18,
                color: isMuted ? theme.colorScheme.onErrorContainer : theme.colorScheme.onSurface,
              ),
            ),
          ),

          const SizedBox(width: 8),

          // MD3 Volume Slider
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4.0,
                activeTrackColor: isMuted
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.3)
                    : actColor,
                inactiveTrackColor: inactColor,
                thumbColor: isMuted
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.5)
                    : actColor,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 5.0,
                  pressedElevation: 3.0,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16.0),
              ),
              child: Slider(
                value: clampedVolume,
                onChanged: widget.onVolumeChanged,
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Volume Percentage
          SizedBox(
            width: 36,
            child: Text(
              '${(clampedVolume * 100).round()}%',
              textAlign: TextAlign.right,
              style: theme.textTheme.labelMedium?.copyWith(
                color: isMuted
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    final retro = context.retro;
    final inactColor = widget.inactiveColor ?? retro.cardColor;
    final borderCol = retro.borderColor;

    return Row(
      children: [
        // Mute / Speaker Icon Button
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleMute,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isMuted
                  ? theme.colorScheme.error.withValues(alpha: 0.15)
                  : retro.cardColor,
              border: Border.all(
                color: isMuted ? theme.colorScheme.error : borderCol,
                width: 1.5,
              ),
              borderRadius: BorderRadius.zero,
            ),
            child: RetroIcon(
              isMuted ? 'volume_mute' : 'volume',
              size: 16,
              color: isMuted ? theme.colorScheme.error : theme.colorScheme.onSurface,
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Track with Thumb
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final barWidth = constraints.maxWidth;
              const barHeight = 12.0;
              const thumbWidth = 10.0;
              const thumbHeight = 18.0;

              void handleVolumeUpdate(double dx) {
                final clamped = dx.clamp(0.0, barWidth);
                final newVol = clamped / barWidth;
                widget.onVolumeChanged(newVol);
              }

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (details) =>
                    handleVolumeUpdate(details.localPosition.dx),
                onHorizontalDragUpdate: (details) =>
                    handleVolumeUpdate(details.localPosition.dx),
                onTapDown: (details) =>
                    handleVolumeUpdate(details.localPosition.dx),
                child: SizedBox(
                  height: thumbHeight,
                  width: barWidth,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      // Inactive + Active Track
                      Container(
                        height: barHeight,
                        width: barWidth,
                        decoration: BoxDecoration(
                          color: inactColor,
                          border: Border.all(
                            color: borderCol,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.zero,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: (barWidth - 3.0) * clampedVolume,
                              decoration: BoxDecoration(
                                color: isMuted
                                    ? theme.colorScheme.onSurface.withValues(alpha: 0.2)
                                    : actColor,
                                borderRadius: BorderRadius.zero,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Thumb
                      Positioned(
                        left: (barWidth - thumbWidth) * clampedVolume,
                        child: Container(
                          width: thumbWidth,
                          height: thumbHeight,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            border: Border.all(
                              color: borderCol,
                              width: 2.0,
                            ),
                            borderRadius: BorderRadius.zero,
                          ),
                          child: Center(
                            child: Container(
                              width: 2,
                              height: 8,
                              color: isMuted
                                  ? theme.colorScheme.onSurface.withValues(alpha: 0.3)
                                  : actColor,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(width: 10),

        // Volume Percentage Indicator
        SizedBox(
          width: 38,
          child: Text(
            '${(clampedVolume * 100).round()}%',
            textAlign: TextAlign.right,
            style: RetroTypography.pixelBadge(
              color: isMuted
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurface.withValues(alpha: 0.8),
              fontSize: 9,
            ),
          ),
        ),
      ],
    );
  }
}
