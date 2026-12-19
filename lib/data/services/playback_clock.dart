import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Samples the player's own clock. Never drives the decoder or advances time
/// independently, so returning to the app cannot accumulate position drift.
class PlaybackClock {
  PlaybackClock(this._sample, {this.onBufferUpdate});

  final void Function() _sample;
  final void Function()? onBufferUpdate;
  bool _bufferUpdatePending = false;
  PlayerEvent? _last;
  Timer? _timer;
  bool _visible = true;

  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;
    if (_last == null) return;
    _schedule();
    if (visible) _tick();
  }

  /// Android reports buffer growth every 500 ms on large tracks. In the
  /// background keep the periodic checkpoint running across these events.
  /// Always propagate seeks, state changes, track changes and a full buffer.
  bool update(PlayerEvent event) {
    final previous = _last;
    final next = event.playbackEvent;
    if (!_visible &&
        event.playing &&
        previous != null &&
        previous.playing == event.playing &&
        next.processingState == ProcessingState.ready &&
        next.bufferedPosition != next.duration &&
        previous.playbackEvent.copyWith(
              bufferedPosition: next.bufferedPosition,
            ) ==
            next) {
      _bufferUpdatePending = true;
      return false;
    }
    // This event publishes the current buffer immediately.
    _bufferUpdatePending = false;
    _last = event;
    _schedule();
    _sample();
    return true;
  }

  void _tick() {
    _sample();
    if (_bufferUpdatePending) {
      _bufferUpdatePending = false;
      onBufferUpdate?.call();
    }
  }

  void _schedule() {
    _timer?.cancel();
    final event = _last;
    if (event == null ||
        !event.playing ||
        event.playbackEvent.processingState != ProcessingState.ready) {
      return;
    }
    // Match just_audio's normal seek bar cadence while the app is visible.
    final duration = event.playbackEvent.duration ?? Duration.zero;
    final period = _visible
        ? Duration(
            microseconds: (duration.inMicroseconds ~/ 800).clamp(16000, 200000),
          )
        : const Duration(seconds: 2);
    _timer = Timer.periodic(period, (_) => _tick());
  }

  void dispose() {
    _timer?.cancel();
    _last = null;
  }
}
