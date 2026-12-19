import 'package:my_music/presentation/widgets/retro_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/core/theme/retro_theme.dart';
import 'package:my_music/presentation/screens/transfer/backup_screen.dart';
import 'package:my_music/domain/models/playlist.dart';
import 'temporary_storage.dart';

void main() {
  useTemporaryStorage();
  testWidgets('narrow screen, reminders disabled, no automatic restore', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: RetroTheme.lightTheme(),
          home: const BackupScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Send music'), findsOneWidget);
    expect(find.text('Restore backup'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Backup reminders').hitTestable(),
      150,
    );
    await tester.pumpAndSettle();
    expect(find.text('Off'), findsOneWidget);
    await tester.tap(find.text('Backup reminders'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly when changed'), findsOneWidget);
  });
  testWidgets('individual playlist export format chooser', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: RetroTheme.darkTheme(),
          home: BackupScreen(
            playlist: Playlist(
              id: 'p',
              name: 'My list',
              songIds: [],
              createdAt: DateTime(2026),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RetroButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('M3U8'), findsOneWidget);
    expect(find.textContaining('include music files'), findsOneWidget);
  });
}
