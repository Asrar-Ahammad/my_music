import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/core/theme/retro_theme.dart';
import 'package:my_music/core/theme/retro_colors.dart';
import 'package:my_music/data/services/share_capture_service.dart';
import 'package:my_music/data/services/listening_history_service.dart';
import 'package:my_music/data/repositories/sound_capsule_repository.dart';
import 'package:my_music/domain/models/listening_event.dart';
import 'package:my_music/domain/models/sound_capsule_stats.dart';
import 'package:my_music/presentation/screens/sound_capsule/sound_capsule_screen.dart';
import 'package:my_music/presentation/screens/sound_capsule/sound_capsule_share_card.dart';
import 'temporary_storage.dart';

void main() {
  useTemporaryStorage();
  final events = [
    for (int i = 0; i < 40; i++)
      ListeningEvent(
        songId: '$i',
        songTitle: i == 39
            ? 'Midnight Drive'
            : 'A very very long name for a single song in a list $i',
        artist: i % 3 == 0 ? 'Kavinsky' : 'Artist $i',
        album: 'Archive $i',
        timestamp: DateTime(2026, i == 0 ? 1 : 2, 1 + i % 26, 10 + i % 9),
        listenedDuration: Duration(minutes: i + 1),
        songDuration: const Duration(minutes: 45),
      ),
  ];
  setUpAll(() async {
    for (final font in ['PressStart2P', 'VT323']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('assets/fonts/$font-Regular.ttf'))).load();
    }
    for (final e in events) {
      await ListeningHistoryService().recordPlay(e);
    }
  });
  testWidgets('navigate months, rankings and share formats on a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 930);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: RetroTheme.lightTheme(),
          home: const SoundCapsuleScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('February 2026'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('January 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top artist'));
    await tester.pumpAndSettle();
    expect(find.text('TOP ARTISTS'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Top song'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Top song'));
    await tester.pumpAndSettle();
    expect(find.text('TOP SONGS'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('SHARE CAPSULE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SHARE CAPSULE'));
    await tester.pumpAndSettle();
    for (final ratio in ShareAspectRatio.values) {
      await tester.ensureVisible(find.text(ratio.name.toUpperCase()));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ratio.name.toUpperCase()));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SoundCapsuleShareCard>(find.byType(SoundCapsuleShareCard))
            .aspectRatio,
        ratio,
      );
    }
  });
  testWidgets('dark posters fit at canonical export sizes', (tester) async {
    final stats = buildCapsules((
      events,
      DateTime(2026, 2),
      CapsulePeriod.monthly,
    )).$2;
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final ratio in ShareAspectRatio.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: RetroTheme.darkTheme(),
          home: Center(
            child: SoundCapsuleShareCard(
              stats: stats,
              palette: RetroColors.darkPalettes.first,
              aspectRatio: ratio,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(SoundCapsuleShareCard)),
        Size(ratio.canonicalWidth, ratio.canonicalHeight),
      );
    }
  });
}
