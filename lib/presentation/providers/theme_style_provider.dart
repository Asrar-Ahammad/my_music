import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/settings_repository.dart';
import 'equalizer_provider.dart';

/// Which top-level visual design system / theme mode is active.
enum AppThemeMode {
  retro,      // 8-bit arcade aesthetic (PressStart2P, chunky borders)
  material,   // Material Design 3 / Material You (tonal, rounded, dynamic color)
  expressive, // Material 3 Expressive (Google Sans, squircle shapes, spring motion)
}

typedef AppThemeStyle = AppThemeMode;

extension AppThemeStyleX on AppThemeMode {
  String get id => name;
  bool get isRetro      => this == AppThemeMode.retro;
  bool get isMaterial   => this == AppThemeMode.material;
  bool get isExpressive => this == AppThemeMode.expressive;

  /// True for any Google Material design system (classic MD3 or Expressive).
  bool get isModern => isMaterial || isExpressive;
  bool get isNothing => false;

  String get displayName {
    switch (this) {
      case AppThemeMode.retro:      return 'Retro';
      case AppThemeMode.material:   return 'Material 3';
      case AppThemeMode.expressive: return 'Material 3 Expressive';
    }
  }

  static AppThemeMode fromId(String id) {
    return AppThemeMode.values.firstWhere(
      (m) => m.name == id,
      orElse: () => AppThemeMode.retro,
    );
  }
}

class ThemeStyleNotifier extends Notifier<AppThemeMode> {
  SettingsRepository get _repository => ref.read(settingsRepositoryProvider);

  @override
  AppThemeMode build() {
    // Only the Retro theme is active; always default to retro regardless of stored value.
    return AppThemeMode.retro;
  }

  Future<void> setStyle(AppThemeMode style) async {
    state = AppThemeMode.retro;
    await _repository.setThemeStyle(AppThemeMode.retro.name);
  }

  Future<void> toggleStyle() async {
    await setStyle(AppThemeMode.retro);
  }
}

final themeStyleProvider =
    NotifierProvider<ThemeStyleNotifier, AppThemeMode>(ThemeStyleNotifier.new);

/// Alias provider for consumers/tests referencing [themeModeProvider].
final themeModeProvider = themeStyleProvider;
