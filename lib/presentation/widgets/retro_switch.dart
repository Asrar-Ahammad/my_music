import 'package:flutter/material.dart';

import '../../core/theme/retro_theme.dart';

/// A controlled switch. The parent owns the value so a cancelled confirmation
/// leaves the thumb in its original position.
class RetroSwitch extends StatefulWidget {
  const RetroSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.activeTrackColor,
    this.activeThumbColor,
    this.inactiveTrackColor,
    this.inactiveThumbColor,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? activeTrackColor;
  final Color? activeThumbColor;
  final Color? inactiveTrackColor;
  final Color? inactiveThumbColor;

  @override
  State<RetroSwitch> createState() => _RetroSwitchState();
}

class _RetroSwitchState extends State<RetroSwitch>
    with TickerProviderStateMixin, ToggleableStateMixin<RetroSwitch> {
  static const _width = 52.0;
  static const _height = 28.0;

  @override
  bool get value => widget.value;

  @override
  bool get tristate => false;

  @override
  ValueChanged<bool?> get onChanged =>
      (next) => widget.onChanged(next!);

  @override
  void didUpdateWidget(RetroSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (value != oldWidget.value) animateToValue();
  }

  @override
  Widget build(BuildContext context) {
    final retro = context.retro;
    final colors = Theme.of(context).colorScheme;
    final highlighted =
        states.contains(WidgetState.focused) ||
        states.contains(WidgetState.hovered);
    final direction = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return Semantics(
      label: widget.label,
      toggled: value,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) {
          positionController.value +=
              direction * details.delta.dx / (_width - _height);
        },
        onHorizontalDragCancel: animateToValue,
        onHorizontalDragEnd: (_) {
          final next = positionController.value >= .5;
          if (next != value) widget.onChanged(next);
          animateToValue();
        },
        child: buildToggleableWithChild(
          mouseCursor: const WidgetStatePropertyAll(SystemMouseCursors.click),
          child: Container(
            color: Colors.transparent,
            width: 60,
            height: 48,
            child: Center(
              child: AnimatedBuilder(
                animation: Listenable.merge([positionController, reaction]),
                builder: (context, _) {
                  final t = positionController.value;
                  return Container(
                    width: _width,
                    height: _height,
                    padding: const EdgeInsets.all(3),
                    alignment: AlignmentDirectional(2 * t - 1, 0),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.zero,
                      color: Color.lerp(
                        widget.inactiveTrackColor ?? retro.cardColor,
                        widget.activeTrackColor ?? retro.accentGreen,
                        t,
                      ),
                      border: Border.all(
                        color: highlighted ? colors.primary : retro.borderColor,
                        width: 2,
                      ),
                    ),
                    child: Container(
                      width: 18 + 2 * reaction.value,
                      height: 18,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.zero,
                        color: Color.lerp(
                          widget.inactiveThumbColor ?? colors.onSurface,
                          widget.activeThumbColor ?? Colors.black,
                          t,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
