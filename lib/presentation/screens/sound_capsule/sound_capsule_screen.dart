import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/retro_colors.dart';
import '../../../core/theme/retro_theme.dart';
import '../../../data/services/share_capture_service.dart';
import '../../../domain/models/sound_capsule_stats.dart';
import '../../providers/palette_provider.dart';
import '../../providers/sound_capsule_provider.dart';
import '../../widgets/retro_album_art.dart';
import '../../widgets/retro_circle_avatar.dart';
import '../../widgets/retro_icon.dart';
import '../../widgets/retro_toast.dart';
import 'capsule_widgets.dart';
import 'sound_capsule_share_card.dart';
import 'top_artists_screen.dart';
import 'top_songs_screen.dart';

class SoundCapsuleScreen extends ConsumerStatefulWidget {
  const SoundCapsuleScreen({super.key});
  @override
  ConsumerState<SoundCapsuleScreen> createState() => _SoundCapsuleScreenState();
}

class _SoundCapsuleScreenState extends ConsumerState<SoundCapsuleScreen> {
  final pages = PageController();
  int index = 0;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void go(int target) {
    if (!pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context) || (index - target).abs() > 1) {
      pages.jumpToPage(target);
    } else {
      pages.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> choose(List<SoundCapsuleStats> months) async {
    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          for (final month in months)
            ListTile(
              title: Text(month.periodLabel, style: pixel(context, 11)),
              subtitle: Text(month.formattedTotalTime, style: mono(context)),
              trailing: month == months[index]
                  ? RetroIcon(
                      'check',
                      size: 18,
                      color: Theme.of(context).colorScheme.onSurface,
                    )
                  : null,
              onTap: () => Navigator.pop(context, month.periodStart),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    final target = ref
        .read(soundCapsuleProvider)
        .availableMonths
        .indexOf(selected);
    if (target >= 0) go(target);
  }

  void about() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SOUND CAPSULE', style: pixel(context, 13)),
          const SizedBox(height: 14),
          Text(
            'Play a song for 30 seconds to count it. Your first 30 seconds are included. Pauses and buffering are excluded.',
            style: mono(context),
          ),
          const SizedBox(height: 12),
          Text(
            'Songs are ranked by plays and artists by listening time. Swipe between months or tap the month to jump to another capsule.',
            style: mono(context),
          ),
          const SizedBox(height: 12),
          Text(
            'Your listening history stays on this device. You choose what to share.',
            style: mono(context),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(soundCapsuleProvider);
    final months = state.monthlyCapsules;
    if (index >= months.length) index = 0;
    final ink = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      appBar: capsuleBar(
        context,
        'SOUND CAPSULE',
        actions: [
          IconButton(
            tooltip: 'About Sound Capsule',
            onPressed: about,
            icon: RetroIcon('info', size: 18, color: ink),
          ),
        ],
      ),
      body: SafeArea(
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : months.isEmpty
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 122,
                        child: Tape(
                          Theme.of(context).colorScheme.primary,
                          context.retro.accentYellow,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        state.error == null
                            ? 'CAPSULE EMPTY'
                            : 'COULD NOT LOAD',
                        style: pixel(context, 13),
                      ),
                      const SizedBox(height: 12),
                      if (state.error == null)
                        Text(
                          'Listen to a song for 30 seconds to start your first capsule.',
                          textAlign: TextAlign.center,
                          style: mono(context),
                        )
                      else
                        TextButton(
                          onPressed: ref
                              .read(soundCapsuleProvider.notifier)
                              .loadStats,
                          child: const Text('RETRY'),
                        ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  SizedBox(
                    width: 640,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Previous month',
                          onPressed: index + 1 < months.length
                              ? () => go(index + 1)
                              : null,
                          icon: RetroIcon(
                            'chevron_left',
                            size: 18,
                            color: index + 1 < months.length
                                ? ink
                                : context.retro.disabledColor,
                          ),
                        ),
                        Expanded(
                          child: TextButton(
                            onPressed: () => choose(months),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    months[index].periodLabel,
                                    style: pixel(context, 12),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                RetroIcon('chevron_down', size: 14, color: ink),
                              ],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next month',
                          onPressed: index > 0 ? () => go(index - 1) : null,
                          icon: RetroIcon(
                            'chevron_right',
                            size: 18,
                            color: index > 0
                                ? ink
                                : context.retro.disabledColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: pages,
                      reverse: true,
                      itemCount: months.length,
                      physics: MediaQuery.disableAnimationsOf(context)
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      onPageChanged: (i) => setState(() => index = i),
                      itemBuilder: (context, i) {
                        final stats = months[i];
                        final start = stats.periodStart;
                        final previous =
                            i + 1 < months.length &&
                                months[i + 1].periodStart ==
                                    DateTime(start.year, start.month - 1)
                            ? months[i + 1]
                            : null;
                        return _Month(
                          key: ValueKey(start),
                          stats: stats,
                          previous: previous,
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Month extends StatefulWidget {
  const _Month({super.key, required this.stats, this.previous});
  final SoundCapsuleStats stats;
  final SoundCapsuleStats? previous;
  @override
  State<_Month> createState() => _MonthState();
}

class _MonthState extends State<_Month> {
  bool expanded = false;
  void share() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ShareModal(stats: widget.stats, repaintKey: GlobalKey()),
  );

  Widget pick(RankedItem item, bool artist) {
    final stats = widget.stats;
    final count = artist ? stats.uniqueArtists : stats.uniqueTracksPlayed;
    final kind = artist ? 'artist' : 'song';
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => artist
              ? TopArtistsScreen(stats: stats)
              : TopSongsScreen(stats: stats),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            if (artist)
              RetroCircleAvatar(
                artPath: item.artPath,
                fallbackText: item.name,
                size: 62,
              )
            else
              RetroAlbumArt(
                artPath: item.artPath,
                title: item.name,
                artist: item.subtitle,
                width: 62,
                height: 62,
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Top $kind', style: mono(context)),
                  const SizedBox(height: 5),
                  Text(
                    item.name,
                    style: pixel(context, 11),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${artist ? shortTime(item.listenTime) : plays(item.playCount)}  /  $count $kind${count == 1 ? "" : "s"} total',
                    style: mono(context),
                  ),
                ],
              ),
            ),
            RetroIcon(
              'chevron_right',
              color: Theme.of(context).colorScheme.onSurface,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Widget metric(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Text(label, style: mono(context))),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: pixel(context, 9),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.stats;
    final accent = Theme.of(context).colorScheme.primary;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final minutes = s.totalListeningTime.inMinutes;
    final streak = s.longestStreak;
    final day = s.dailyStats.isEmpty
        ? null
        : s.dailyStats.reduce((a, b) => a.totalTime >= b.totalTime ? a : b);
    final graph = expanded
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(),
                const SizedBox(height: 10),
                Text('DAILY LISTENING', style: pixel(context, 9)),
                const SizedBox(height: 14),
                ListeningBars(
                  s.dailyStats.map((d) => d.totalTime.inMilliseconds).toList(),
                  color: accent,
                  label: 'Daily listening time',
                  start: 'Day 1',
                  end: 'Day ${s.dailyStats.length}',
                ),
                metric(
                  'Per active day',
                  shortTime(s.totalListeningTime ~/ s.daysActive),
                ),
                if (day != null)
                  metric(
                    'Busiest date',
                    '${DateFormat.MMMd().format(day.date)} · ${shortTime(day.totalTime)}',
                  ),
                if (widget.previous != null)
                  metric(
                    widget.previous!.periodLabel,
                    widget.previous!.formattedTotalTime,
                  ),
              ],
            ),
          )
        : const SizedBox(width: double.infinity);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          key: PageStorageKey(s.periodStart),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            Panel(
              child: Column(
                children: [
                  Semantics(
                    button: true,
                    expanded: expanded,
                    child: InkWell(
                      onTap: () => setState(() => expanded = !expanded),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Time listened',
                                        style: mono(context),
                                      ),
                                      const SizedBox(height: 10),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          minutes == 0
                                              ? '<1 minute'
                                              : NumberFormat.decimalPattern()
                                                    .format(minutes),
                                          style: pixel(
                                            context,
                                            minutes == 0 ? 15 : 26,
                                          ),
                                        ),
                                      ),
                                      if (minutes > 0)
                                        Text(
                                          minutes == 1 ? 'minute' : 'minutes',
                                          style: mono(context),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  flex: 1,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 142,
                                    ),
                                    child: Tape(
                                      accent,
                                      context.retro.accentYellow,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Divider(
                              color: context.retro.borderSubtle,
                              height: 1,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${s.daysActive} active ${s.daysActive == 1 ? "day" : "days"}  ·  ${plays(s.totalTracksPlayed)}',
                                    style: mono(context),
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: expanded ? 0.25 : 0,
                                  duration: reduced
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  child: RetroIcon(
                                    'chevron_right',
                                    size: 14,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (reduced)
                    graph
                  else
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: graph,
                    ),
                ],
              ),
            ),
            const SectionTitle('ON REPEAT'),
            Panel(
              child: Column(
                children: [
                  if (s.topArtists.isNotEmpty) pick(s.topArtists.first, true),
                  Divider(height: 1, color: context.retro.borderSubtle),
                  if (s.topSongs.isNotEmpty) pick(s.topSongs.first, false),
                ],
              ),
            ),
            const SectionTitle('LISTENING HABITS'),
            Panel(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 14,
                ),
                child: Column(
                  children: [
                    metric('Peak hour', hourLabel(s.peakHour)),
                    if (s.mostActiveDay != null)
                      metric('Top weekday', s.mostActiveDay!.label),
                    metric('Albums', '${s.uniqueAlbums}'),
                    if (streak != null)
                      metric('${streak.days}-day streak', streak.artistName),
                    if (s.topAlbums.isNotEmpty)
                      metric('Top album', s.topAlbums.first.name),
                    if (s.throwbacks.isNotEmpty)
                      metric('Back after 60+ days', s.throwbacks.first.name),
                    if (s.unlikelyCombos.isNotEmpty)
                      metric(
                        'Genre mix',
                        '${s.unlikelyCombos.first.genreA} + ${s.unlikelyCombos.first.genreB}',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: const RoundedRectangleBorder(),
                side: context.retro.borderSide,
              ),
              onPressed: share,
              icon: RetroIcon(
                'share',
                size: 16,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              label: Text('SHARE CAPSULE', style: pixel(context, 10)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareModal extends ConsumerStatefulWidget {
  final SoundCapsuleStats stats;
  final GlobalKey repaintKey;

  const _ShareModal({required this.stats, required this.repaintKey});

  @override
  ConsumerState<_ShareModal> createState() => _ShareModalState();
}

class _ShareModalState extends ConsumerState<_ShareModal> {
  RetroPaletteData? _selectedPalette;
  ShareAspectRatio _selectedRatio = ShareAspectRatio.story;
  bool _isCapturing = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final retro = context.retro;
    final paletteState = ref.watch(paletteProvider);
    final isDark = theme.brightness == Brightness.dark;

    final defaultPalette = isDark
        ? RetroColors.getDarkPalette(paletteState.darkPaletteId)
        : RetroColors.getLightPalette(paletteState.lightPaletteId);

    final activePalette = _selectedPalette ?? defaultPalette;
    final allPalettes = [
      ...RetroColors.darkPalettes,
      ...RetroColors.lightPalettes,
    ];
    return SafeArea(
      child: FractionallySizedBox(
        heightFactor: .94,
        child: AbsorbPointer(
          absorbing: _isCapturing,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('SHARE CAPSULE', style: pixel(context, 11)),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: RetroIcon(
                        'close',
                        size: 18,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            height: (box.maxHeight - 195).clamp(245.0, 620.0),
                            padding: const EdgeInsets.all(12),
                            color: retro.cardColor,
                            child: FittedBox(
                              child: RepaintBoundary(
                                key: widget.repaintKey,
                                child: SoundCapsuleShareCard(
                                  stats: widget.stats,
                                  palette: activePalette,
                                  aspectRatio: _selectedRatio,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              for (final ratio in ShareAspectRatio.values)
                                Expanded(
                                  child: Semantics(
                                    selected: ratio == _selectedRatio,
                                    child: Material(
                                      color: ratio == _selectedRatio
                                          ? retro.cardColor
                                          : Colors.transparent,
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => _selectedRatio = ratio,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                width: 3,
                                                color: ratio == _selectedRatio
                                                    ? theme.colorScheme.primary
                                                    : retro.borderSubtle,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                ratio.name.toUpperCase(),
                                                style: pixel(context, 9),
                                              ),
                                              Text(
                                                ratio.label.split(' ').last,
                                                style: mono(context),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(activePalette.name, style: mono(context)),
                          SizedBox(
                            height: 60,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final p in allPalettes)
                                  Semantics(
                                    selected: activePalette.id == p.id,
                                    button: true,
                                    label: p.name,
                                    child: InkWell(
                                      onTap: () =>
                                          setState(() => _selectedPalette = p),
                                      child: Container(
                                        width: 62,
                                        margin: const EdgeInsets.fromLTRB(
                                          0,
                                          6,
                                          8,
                                          6,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            width: 2,
                                            color: activePalette.id == p.id
                                                ? theme.colorScheme.onSurface
                                                : retro.borderSubtle,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            for (final color in p.swatchColors)
                                              Expanded(
                                                child: ColoredBox(color: color),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_isCapturing) const LinearProgressIndicator(),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          side: retro.borderSide,
                          shape: const RoundedRectangleBorder(),
                        ),
                        onPressed: _handleSaveToGallery,
                        child: Text('SAVE', style: pixel(context, 10)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          shape: const RoundedRectangleBorder(),
                        ),
                        onPressed: _handleShare,
                        child: Text(
                          'SHARE',
                          style: pixel(
                            context,
                            10,
                          ).copyWith(color: theme.colorScheme.onPrimary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleShare() async {
    setState(() => _isCapturing = true);
    try {
      await ShareCaptureService.shareCard(
        repaintKey: widget.repaintKey,
        cardName: widget.stats.periodLabel.replaceAll(' ', '_'),
        shareText:
            '🎧 My ${widget.stats.periodLabel} Sound Capsule on myMusic!',
        pixelRatio: 2.4,
      );
    } catch (e) {
      if (mounted) {
        RetroToast.show(context, 'Failed to share: $e', icon: 'close');
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _handleSaveToGallery() async {
    setState(() => _isCapturing = true);
    try {
      await ShareCaptureService.saveToGallery(
        repaintKey: widget.repaintKey,
        cardName: widget.stats.periodLabel.replaceAll(' ', '_'),
        pixelRatio: 2.4,
      );
      if (mounted) {
        RetroToast.show(context, 'Saved to gallery!', icon: 'check');
      }
    } catch (e) {
      if (mounted) {
        RetroToast.show(context, 'Failed to save: $e', icon: 'close');
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }
}
