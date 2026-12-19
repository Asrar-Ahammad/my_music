import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/core/theme/retro_theme.dart';
import 'package:my_music/presentation/widgets/retro_switch.dart';

void main() {
  testWidgets('Square switch supports tap, drag and keyboard input', (
    tester,
  ) async {
    var enabled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: RetroTheme.darkTheme(),
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, update) => RetroSwitch(
                value: enabled,
                label: 'Spatial audio',
                onChanged: (next) => update(() => enabled = next),
              ),
            ),
          ),
        ),
      ),
    );
    final toggle = find.byType(RetroSwitch);
    void checkCorners() {
      final boxes = tester
          .widgetList<Container>(
            find.descendant(of: toggle, matching: find.byType(Container)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>();
      expect(boxes, hasLength(2));
      for (final box in boxes) {
        expect(box.borderRadius, BorderRadius.zero);
      }
    }

    checkCorners();
    await tester.tapAt(tester.getTopLeft(toggle) + const Offset(6, 4));
    await tester.pumpAndSettle();
    expect(enabled, isTrue);
    checkCorners();
    await tester.drag(toggle, const Offset(-48, 0));
    await tester.pumpAndSettle();
    expect(enabled, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(enabled, isTrue);
  });
}
