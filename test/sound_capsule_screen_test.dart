import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/core/theme/retro_theme.dart';
import 'package:my_music/data/services/listening_history_service.dart';
import 'package:my_music/domain/models/listening_event.dart';
import 'package:my_music/presentation/screens/sound_capsule/sound_capsule_screen.dart';
import 'temporary_storage.dart';

void main() {
  useTemporaryStorage();
  testWidgets(
    'empty capsule refreshes on play and expands with motion disabled',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: RetroTheme.lightTheme(),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SoundCapsuleScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CAPSULE EMPTY'), findsOneWidget);
      await tester.runAsync(
        () => ListeningHistoryService().recordPlay(
          ListeningEvent(
            songId: 'one',
            songTitle: 'One',
            artist: 'Band',
            album: 'Album',
            listenedDuration: const Duration(seconds: 45),
            songDuration: const Duration(minutes: 3),
            timestamp: DateTime(2026, 2, 1, 9),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('<1 minute'), findsOneWidget);
      await tester.tap(find.text('Time listened'));
      await tester.pump();
      expect(find.textContaining('Per active day'), findsOneWidget);
      expect(
        tester
            .widget<AnimatedRotation>(find.byType(AnimatedRotation).first)
            .duration,
        Duration.zero,
      );
    },
  );
}
