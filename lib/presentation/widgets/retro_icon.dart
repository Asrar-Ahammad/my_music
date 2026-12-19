import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/theme/material_theme.dart';

/// Renders icons adapting to the active design system:
/// - **Material 3**: Maps to official Material 3 Rounded icons (as per M3 icon guidelines)
/// - **Retro mode**: Renders crisp Pixelarticons SVGs for the 8-bit arcade aesthetic.
class RetroIcon extends StatelessWidget {
  final String iconName; // e.g. 'play', 'pause', 'skip_next'
  final Color? color;
  final double size;
  final IconData? md3Icon;

  const RetroIcon(
    this.iconName, {
    super.key,
    this.color,
    this.size = 24.0,
    this.md3Icon,
  });

  /// Map of retro icon asset identifiers to expressive Material 3 icons.
  static const Map<String, IconData> _m3IconMap = {
    'play': Icons.play_arrow_rounded,
    'pause': Icons.pause_rounded,
    'skip_next': Icons.skip_next_rounded,
    'skip_prev': Icons.skip_previous_rounded,
    'shuffle': Icons.shuffle_rounded,
    'repeat': Icons.repeat_rounded,
    'repeat_all': Icons.repeat_rounded,
    'repeat_one': Icons.repeat_one_rounded,
    'repeat_dot': Icons.repeat_on_rounded,
    'heart': Icons.favorite_border_rounded,
    'heart_filled': Icons.favorite_rounded,
    'search': Icons.search_rounded,
    'settings': Icons.settings_rounded,
    'folder': Icons.folder_outlined,
    'disc': Icons.album_rounded,
    'vinyl': Icons.album_outlined,
    'cassette': Icons.audio_file_rounded,
    'equalizer': Icons.equalizer_rounded,
    'sliders': Icons.tune_rounded,
    'volume': Icons.volume_up_rounded,
    'volume_mute': Icons.volume_off_rounded,
    'clock': Icons.schedule_rounded,
    'close': Icons.close_rounded,
    'check': Icons.check_rounded,
    'plus': Icons.add_rounded,
    'trash': Icons.delete_outline_rounded,
    'edit': Icons.edit_outlined,
    'share': Icons.share_rounded,
    'info': Icons.info_outline_rounded,
    'history': Icons.history_rounded,
    'queue': Icons.queue_music_rounded,
    'playlist': Icons.playlist_play_rounded,
    'refresh': Icons.refresh_rounded,
    'more_vertical': Icons.more_vert_rounded,
    'arrow_left': Icons.arrow_back_rounded,
    'arrow_up': Icons.arrow_upward_rounded,
    'arrow_down': Icons.arrow_downward_rounded,
    'chevron_left': Icons.chevron_left_rounded,
    'chevron_right': Icons.chevron_right_rounded,
    'chevron_down': Icons.keyboard_arrow_down_rounded,
    'headphone': Icons.headphones_rounded,
    'speaker': Icons.speaker_rounded,
    'sun': Icons.light_mode_rounded,
    'moon': Icons.dark_mode_rounded,
    'sound_capsule': Icons.insights_rounded,
    'sparkles': Icons.auto_awesome_rounded,
    'grid': Icons.grid_view_rounded,
    'list': Icons.view_list_rounded,
    'sort': Icons.sort_rounded,
    'user': Icons.person_rounded,
    'arcade': Icons.sports_esports_rounded,
    'drag_handle': Icons.drag_handle_rounded,
    'music': Icons.music_note_rounded,
    'dolby_atmos': Icons.surround_sound_rounded,
    'preset_cinema': Icons.theaters_rounded,
    'preset_holographic': Icons.blur_on_rounded,
    'preset_studio': Icons.graphic_eq_rounded,
    'preset_transaural': Icons.spatial_audio_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final inheritedColor = iconTheme.color;
    final effectiveColor =
        color ?? inheritedColor ?? Theme.of(context).colorScheme.onSurface;

    final isMd3 = Theme.of(context).extension<MaterialThemeTokens>() != null;

    if (isMd3) {
      final m3IconData = md3Icon ?? _m3IconMap[iconName];
      if (m3IconData != null) {
        return Icon(
          m3IconData,
          size: size,
          color: effectiveColor,
        );
      }
    }

    // Retro fallback: pixel SVG
    return SvgPicture.asset(
      'assets/icons/$iconName.svg',
      width: size,
      height: size,
      fit: BoxFit.contain,
      colorFilter: ColorFilter.mode(
        effectiveColor,
        BlendMode.srcIn,
      ),
    );
  }
}
