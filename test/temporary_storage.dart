import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:my_music/data/services/storage_service.dart';

/// Provide production settings defaults without touching the user's library.
void useTemporaryStorage() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final dir = await Directory.systemTemp.createTemp('music-widget-');
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    await StorageService().init(dir.path);
  });
}
