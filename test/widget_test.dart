import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_music/main.dart';
import 'package:my_music/presentation/screens/onboarding/onboarding_screen.dart';

import 'temporary_storage.dart';

void main() {
  useTemporaryStorage();

  testWidgets('First launch opens onboarding in the music app', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: RetroMusicApp()));
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });
}
