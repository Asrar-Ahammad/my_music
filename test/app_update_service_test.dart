import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/core/theme/retro_theme.dart';
import 'package:my_music/data/services/app_update_service.dart';
import 'package:my_music/presentation/providers/app_update_provider.dart';
import 'package:my_music/presentation/widgets/app_update_dialog.dart';

class _FakeUpdateService extends AppUpdateService {
  final UpdateCheckResult result;

  _FakeUpdateService(this.result);

  @override
  Future<UpdateCheckResult> checkForUpdate() async => result;
}

void main() {
  test('launch prompts only for a release newer than the installed build', () async {
    final version = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((line) => line.startsWith('version:'))
        .split(':').last.trim().split('+').first;
    final nextMajor = int.parse(version.split('.').first) + 1;
    for (final tag in ['v$version', 'v$nextMajor.0.0']) {
      final dio = Dio();
      dio.interceptors.add(InterceptorsWrapper(
        onRequest: (request, handler) => handler.resolve(
          Response<Map<String, dynamic>>(
            requestOptions: request,
            data: {'tag_name': tag},
            statusCode: 200,
          ),
        ),
      ));
      final container = ProviderContainer(overrides: [
        appUpdateServiceProvider.overrideWithValue(AppUpdateService(dio: dio)),
      ]);
      addTearDown(container.dispose);
      final prompt = await container
          .read(appUpdateProvider.notifier)
          .checkForUpdate(silent: true);
      final state = container.read(appUpdateProvider);
      expect(state.currentVersion, version);
      expect(state.latestRelease?.tagName, tag);
      expect(prompt, tag != 'v$version');
      expect(state.hasUpdate, prompt);
    }
  });

  group('GitHubRelease.fromJson', () {
    test('parses metadata and prefers arm64 apk asset', () {
      final release = GitHubRelease.fromJson({
        'tag_name': 'v2.6.0',
        'name': 'MyMusic v2.6.0',
        'body': '- Added in-app updater\n- Fixed bug',
        'published_at': '2026-12-19T05:00:00Z',
        'html_url': 'https://github.com/Asrar-Ahammad/my_music/releases/tag/v2.6.0',
        'assets': [
          {
            'name': 'app-armeabi-v7a-release.apk',
            'browser_download_url': 'https://example.com/v7a.apk',
            'size': 1024,
          },
          {
            'name': 'app-arm64-v8a-release.apk',
            'browser_download_url': 'https://example.com/arm64.apk',
            'size': 2048,
          },
        ],
      });

      expect(release.version, '2.6.0');
      expect(release.name, 'MyMusic v2.6.0');
      expect(release.apkDownloadUrl, 'https://example.com/arm64.apk');
      expect(release.apkSizeBytes, 2048);
      expect(release.hasApkAsset, isTrue);
    });
  });

  group('AppUpdateService.isNewerVersion', () {
    test('compares semver correctly', () {
      expect(AppUpdateService.isNewerVersion('2.5.1', '2.5.0'), isTrue);
      expect(AppUpdateService.isNewerVersion('v2.6.0', '2.5.0'), isTrue);
      expect(AppUpdateService.isNewerVersion('3.0.0', '2.9.9'), isTrue);
      expect(AppUpdateService.isNewerVersion('2.5.0', '2.5.0'), isFalse);
      expect(AppUpdateService.isNewerVersion('2.4.9', '2.5.0'), isFalse);
      expect(AppUpdateService.isNewerVersion('2.5.0+16', '2.5.0'), isFalse);
    });
  });

  testWidgets('AppUpdateDialog displays version badges and release notes', (tester) async {
    final release = GitHubRelease(
      tagName: 'v2.6.0',
      version: '2.6.0',
      name: 'Retro Update 2.6',
      changelog: '- Added GitHub auto-updater\n- Improved playback',
      htmlUrl: 'https://github.com/Asrar-Ahammad/my_music/releases/tag/v2.6.0',
      apkDownloadUrl: 'https://example.com/my_music.apk',
      apkFileName: 'my_music.apk',
      apkSizeBytes: 15 * 1024 * 1024,
    );

    final container = ProviderContainer(
      overrides: [
        appUpdateServiceProvider.overrideWithValue(
          _FakeUpdateService(
            UpdateCheckResult(
              hasUpdate: true,
              currentVersion: '2.5.0',
              latestRelease: release,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(appUpdateProvider.notifier).checkForUpdate();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: RetroTheme.darkTheme(),
          home: const Scaffold(
            body: AppUpdateDialog(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('UPDATE AVAILABLE'), findsOneWidget);
    expect(find.text('v2.5.0'), findsOneWidget);
    expect(find.text('v2.6.0'), findsOneWidget);
    expect(find.textContaining('Added GitHub auto-updater'), findsOneWidget);
    expect(find.text('DOWNLOAD & INSTALL'), findsOneWidget);
    expect(find.text('LATER'), findsOneWidget);
  });
}
