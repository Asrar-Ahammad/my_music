import 'package:hive/hive.dart';
import '../../core/constants/app_constants.dart';

/// Replay a local, validated write set before repositories read any boxes.
class TransferJournal {
  static const key = 'transfer.commit.v1';
  static Future<void> recover() async {
    final settings = Hive.box(AppConstants.settingsBox);
    final changes = settings.get(key);
    if (changes is! Map) return;
    for (final e in changes.entries) {
      final box = Hive.box(e.key);
      await box.putAll(Map<dynamic, dynamic>.from(e.value));
      await box.flush();
    }
    await settings.delete(key);
  }

  static Future<void> commit(Map<String, Map<String, dynamic>> changes) async {
    final settings = Hive.box(AppConstants.settingsBox);
    if (settings.containsKey(key)) {
      throw StateError('Restart to finish the previous restore');
    }
    await settings.put(key, changes);
    await settings.flush();
    await recover();
  }
}
