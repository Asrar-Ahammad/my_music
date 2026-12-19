import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:my_music/data/services/playback_clock.dart';

void main() {
  final playing = PlayerEvent(
    playing: true,
    playbackEvent: PlaybackEvent(
      processingState: ProcessingState.ready,
      duration: const Duration(minutes: 4),
      currentIndex: 0,
    ),
  );

  testWidgets('background buffer events cannot starve position checkpoints', (
    tester,
  ) async {
    var samples = 0;
    var bufferUpdates = 0;
    final clock = PlaybackClock(
      () => samples++,
      onBufferUpdate: () => bufferUpdates++,
    );
    clock.update(playing);
    await tester.pump(const Duration(seconds: 10));
    expect(samples, 51);
    clock.setVisible(false);
    for (var i = 1; i <= 20; i++) {
      await tester.pump(const Duration(milliseconds: 500));
      final event = playing.playbackEvent.copyWith(
        bufferedPosition: Duration(seconds: i),
      );
      expect(clock.update(playing.copyWith(playbackEvent: event)), isFalse);
    }
    expect(samples, 56);
    expect(bufferUpdates, 5);
    clock.setVisible(true);
    expect(samples, 57);
    expect(bufferUpdates, 6);
    await tester.pump(const Duration(milliseconds: 200));
    expect(samples, 58);
    clock.dispose();
  });

  testWidgets(
    'seeks, track changes, pause and buffering take effect immediately',
    (tester) async {
      var samples = 0;
      final clock = PlaybackClock(() => samples++);
      clock.setVisible(false);
      clock.update(playing);
      final seek = playing.playbackEvent.copyWith(
        updatePosition: const Duration(seconds: 45),
      );
      expect(clock.update(playing.copyWith(playbackEvent: seek)), isTrue);
      final next = playing.playbackEvent.copyWith(currentIndex: 1);
      expect(clock.update(playing.copyWith(playbackEvent: next)), isTrue);
      expect(samples, 3);
      clock.update(playing.copyWith(playing: false));
      await tester.pump(const Duration(seconds: 10));
      expect(samples, 4);
      clock.update(
        playing.copyWith(
          playbackEvent: next.copyWith(
            processingState: ProcessingState.buffering,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 10));
      expect(samples, 5);
      clock.update(playing);
      clock.dispose();
      await tester.pump(const Duration(seconds: 10));
      expect(samples, 6);
    },
  );
}
