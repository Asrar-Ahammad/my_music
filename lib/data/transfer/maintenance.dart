import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/models/song.dart';
import 'catalog.dart';
import 'package.dart';
import 'restore.dart';

/// Subscribe only to local changes. No periodic directory scan.
class BackupMaintenance {
  static const platform = MethodChannel('mymusic/transfer');
  static final _listeners = <StreamSubscription>[];
  static bool _dirty = false;
  static Future<void> start() async {
    if (!Platform.isAndroid) return;
    for (final listener in _listeners) {
      await listener.cancel();
    }
    _listeners.clear();
    final days = prefs.get('transfer.days', defaultValue: 0) as int;
    if (days == 0) return;
    await platform.invokeMethod('reminder', days);
    for (final box in [
      AppConstants.favoritesBox,
      AppConstants.playlistsBox,
      AppConstants.listeningHistoryBox,
      AppConstants.settingsBox,
      AppConstants.aiSongTagsBox,
    ]) {
      if (!Hive.isBoxOpen(box)) continue;
      _listeners.add(
        Hive.box(box).watch().listen((e) {
          if (box == AppConstants.settingsBox) {
            if (e.key == 'transfer.revision') {
              _dirty = false;
              return;
            }
            if (![
              ...appearance,
              ...audioKeys,
              'recently_played_items',
            ].contains(e.key)) {
              return;
            }
          }
          markChanged();
        }),
      );
    }
  }

  static void markChanged() {
    if (!Platform.isAndroid ||
        _dirty ||
        !prefs.containsKey('transfer.last') ||
        prefs.get('transfer.days', defaultValue: 0) == 0) {
      return;
    }
    _dirty = true;
    unawaited(platform.invokeMethod<void>('dirty', true).catchError((_) {}));
  }

  static bool matching = false;
  static Future<bool> afterScan(List<Song> songs) async {
    if (!Hive.isBoxOpen(AppConstants.settingsBox) || matching) return false;
    if (prefs.containsKey('transfer.last') &&
        prefs.get('transfer.days', defaultValue: 0) != 0 &&
        prefs.get('transfer.revision') != revision(songs)) {
      markChanged();
    }
    final pending = obj(prefs.get('transfer.pending', defaultValue: {}));
    if (pending.isEmpty || songs.isEmpty) return false;
    matching = true;
    try {
      final source = LiveSource({
        'version': 1,
        'kind': 'playlist',
        'tracks': pending.values.toList(),
        'objects': {},
      }, {});
      final plan = RestorePlan(source, songs, {});
      await plan.prepare((_, _, _) {});
      if (plan.matched.isEmpty) return false;
      await plan.commit();
      return true;
    } finally {
      matching = false;
    }
  }
}
