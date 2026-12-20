import '../../../data/transfer/maintenance.dart';
import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/theme/retro_theme.dart';
import '../../../core/theme/retro_typography.dart';
import '../../../core/utils/permission_helper.dart';
import '../../../data/services/storage_service.dart';
import '../../../data/services/spatial_audio_service.dart';
import '../../../data/transfer/catalog.dart';
import '../../../data/transfer/package.dart';
import '../../../data/transfer/restore.dart';
import '../../../data/transfer/wifi.dart';
import '../../../domain/models/playlist.dart';
import '../../../domain/models/song.dart';
import '../../providers/library_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../providers/recently_played_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/retro_button.dart';
import '../../widgets/retro_switch.dart';
import '../../widgets/retro_icon.dart';

enum TransferAction {
  send,
  receive,
  backup,
  update,
  restore,
  playlist,
  importList,
  locate,
  consolidate,
}

const bridge = MethodChannel('mymusic/transfer');
const labels = {
  'playlists': 'Playlists',
  'favorites': 'Favorites',
  'history': 'Sound Capsule history',
  'recents': 'Recently played',
  'covers': 'Playlist covers',
  'lyrics': 'Local lyrics',
  'tags': 'Song tags',
  'appearance': 'Appearance',
  'queue': 'Playback queue',
  'position': 'Last position',
  'modes': 'Shuffle and repeat',
  'preset': 'EQ preset',
  'bands': 'Custom EQ bands',
  'spatial': 'Spatial audio',
};
String amount(int n) {
  if (n < 1024) return '$n B';
  final u = n >= 1 << 30
      ? 3
      : n >= 1 << 20
      ? 2
      : 1;
  return '${(n / (1 << (u * 10))).toStringAsFixed(1)} ${['', 'KB', 'MB', 'GB'][u]}';
}

class _Cancel implements Exception {}

class BackupScreen extends ConsumerStatefulWidget {
  final Playlist? playlist;
  final TransferAction? action;
  const BackupScreen({super.key, this.playlist, this.action});
  @override
  ConsumerState<BackupScreen> createState() => _BackupState();
}

class _BackupState extends ConsumerState<BackupScreen> {
  final include = {...defaults};
  bool busy = false,
      paused = false,
      cancel = false,
      charging = false,
      encrypt = false,
      audio = true,
      optimize = false,
      committing = false;
  String stage = '', result = '';
  int done = 0, total = 0, lastTick = 0, started = 0;
  Sender? sender;
  Receiver? receiver;
  bool connected = false;
  final store = StorageService();
  List<Song> get songs => ref.read(libraryProvider).allSongs;
  final mapping = <String, String>{};
  final choices = <String, String>{};
  int split = 2;
  bool get native => Platform.isAndroid;
  @override
  void initState() {
    super.initState();
    if (widget.action != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) run(widget.action!);
      });
    }
  }

  @override
  void dispose() {
    cancel = true;
    sender?.close();
    receiver?.close();
    if (busy) {
      bridge.setMethodCallHandler(null);
      if (native) unawaited(bridge.invokeMethod('stop'));
    }
    super.dispose();
  }

  TextStyle get body => RetroTypography.retroMono(
    color: Theme.of(context).colorScheme.onSurface,
    fontSize: 17,
  );
  TextStyle get heading => RetroTypography.pixelHeader(
    color: Theme.of(context).colorScheme.onSurface,
    fontSize: 10,
    height: 1.5,
  );
  Widget title(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(text, style: heading),
  );
  Widget item(String label, String subtitle, String icon, VoidCallback onTap) =>
      Material(
        color: context.retro.cardColor,
        child: ListTile(
          leading: RetroIcon(
            icon,
            size: 20,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: Text(label, style: heading),
          subtitle: Text(subtitle, style: body),
          onTap: onTap,
          trailing: RetroIcon(
            'chevron_right',
            size: 14,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      );
  Widget group(List<Widget> items) => Container(
    decoration: BoxDecoration(border: context.retro.border),
    child: Column(
      children: [
        for (final (i, w) in items.indexed) ...[
          if (i > 0) Divider(height: 1, color: context.retro.borderSubtle),
          w,
        ],
      ],
    ),
  );
  Widget toggle(String name, bool value, ValueChanged<bool> change) => Row(
    children: [
      Expanded(child: Text(name, style: body)),
      RetroSwitch(label: name, value: value, onChanged: change),
    ],
  );
  Future<T> sheet<T>(
    String label,
    Widget Function(BuildContext, StateSetter) build,
  ) async {
    if (!mounted || cancel) throw _Cancel();
    final value = await showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 250),
              reverseDuration: Duration(milliseconds: 200),
            ),
      shape: const RoundedRectangleBorder(),
      backgroundColor: context.retro.cardColor,
      builder: (ctx) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * .85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(label, style: heading)),
                        IconButton(
                          tooltip: 'Close',
                          icon: const RetroIcon('close'),
                          onPressed: () => Navigator.pop(c),
                        ),
                      ],
                    ),
                    const Divider(),
                    build(c, set),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (value == null || !mounted) throw _Cancel();
    return value;
  }

  Widget next(BuildContext c, String label, {bool enabled = true}) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: RetroButton(
      label: label,
      fontSize: 10,
      onPressed: enabled ? () => Navigator.pop(c, true) : null,
    ),
  );
  Future<bool> confirm(
    String label,
    String msg, [
    String action = 'CONTINUE',
  ]) => sheet<bool>(
    label,
    (c, set) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(msg, style: body),
        next(c, action),
      ],
    ),
  );
  Future<String> select(String label, Map<String, String> options) {
    final entries = options.entries.toList();
    return sheet<String>(label, (c, set) {
      Widget row(int i) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(entries[i].value, style: body),
        trailing: const RetroIcon('chevron_right', size: 14),
        onTap: () => Navigator.pop(c, entries[i].key),
      );
      if (entries.length < 10) {
        return Column(
          children: [for (var i = 0; i < entries.length; i++) row(i)],
        );
      }
      return SizedBox(
        height: MediaQuery.sizeOf(c).height * .56,
        child: ListView.builder(
          itemCount: entries.length,
          itemBuilder: (_, i) => row(i),
        ),
      );
    });
  }

  Future<String> password(bool create) async {
    String value = '', repeat = '';
    await sheet<bool>(
      'BACKUP PASSWORD',
      (c, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Passwords cannot be recovered. Keep a copy somewhere safe.',
            style: body,
          ),
          TextField(
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Password'),
            onChanged: (v) => set(() => value = v),
          ),
          if (create)
            TextField(
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Confirm password'),
              onChanged: (v) => set(() => repeat = v),
            ),
          next(
            c,
            create ? 'PROTECT BACKUP' : 'UNLOCK',
            enabled: value.isNotEmpty && (!create || repeat == value),
          ),
        ],
      ),
    );
    return value;
  }

  Future<void> options({
    required bool exporting,
    bool individual = false,
    bool wifi = false,
    bool update = false,
  }) async {
    await sheet<bool>(
      exporting ? 'WHAT TO TRANSFER' : 'WHAT TO RESTORE',
      (c, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (exporting && !update)
            toggle('Include audio files', audio, (v) => set(() => audio = v)),
          for (final e in labels.entries)
            if (!individual || ['covers', 'lyrics'].contains(e.key))
              if (!['position', 'modes'].contains(e.key) ||
                  include.contains('queue'))
                toggle(
                  e.value,
                  include.contains(e.key),
                  (v) => set(() {
                    if (v) {
                      include.add(e.key);
                    } else {
                      include.remove(e.key);
                    }
                  }),
                ),
          if (!individual)
            Text(
              'Playback restores paused. Unsupported audio settings are skipped.',
              style: body,
            ),
          if (exporting && !wifi) ...[
            if (!update)
              toggle(
                'Password protection',
                encrypt,
                (v) => set(() => encrypt = v),
              ),
            if (!encrypt)
              Text(
                'Unencrypted. Anyone with the files can read them.',
                style: body,
              ),
            DropdownButton<int>(
              value: split,
              isExpanded: true,
              items: [
                for (final v in [1, 2, 4, 0])
                  DropdownMenuItem(
                    value: v,
                    child: Text(
                      v == 0 ? 'Single file' : 'Split every $v GiB',
                      style: body,
                    ),
                  ),
              ],
              onChanged: (v) => set(() => split = v!),
            ),
          ],
          next(c, 'CONTINUE'),
        ],
      ),
    );
  }

  Future<String> folder(String label, {bool writable = true}) async {
    await confirm(
      label,
      'Select a local folder on this phone, a memory card or a connected drive. Keep the drive connected until verification finishes.',
      'SELECT FOLDER',
    );
    final dir = await FilePickerPlatform.instance.getDirectoryPath(
      dialogTitle: label,
    );
    if (dir == null) throw _Cancel();
    if (!p.isAbsolute(dir) || !await Directory(dir).exists()) {
      throw StateError('Choose a mounted local folder');
    }
    if (native && !writable) {
      try {
        await Directory(dir).list(followLinks: false).isEmpty;
      } on FileSystemException {
        await confirm(
          'STORAGE ACCESS',
          'Android needs file access to read backups and their numbered parts in place.',
          'OPEN SETTINGS',
        );
        if (!(await Permission.manageExternalStorage.request()).isGranted) {
          throw StateError('Cannot read this folder');
        }
      }
    }
    if (writable && native) {
      var info = await bridge.invokeMapMethod<String, dynamic>('space', dir);
      if (info?['write'] != true) {
        await confirm(
          'STORAGE ACCESS',
          'This folder needs Android file access for large audio files. Grant access or choose a writable folder.',
          'OPEN SETTINGS',
        );
        await Permission.manageExternalStorage.request();
        info = await bridge.invokeMapMethod<String, dynamic>('space', dir);
        if (info?['write'] != true) throw StateError('Folder is not writable');
      }
    }
    return dir;
  }

  Future<File> pick({bool list = false}) async {
    final dir = Directory(await folder('OPEN BACKUP FOLDER', writable: false));
    final files = await dir
        .list(followLinks: false)
        .where(
          (e) =>
              e is File &&
              [
                '.mymusic',
                if (list) '.m3u8',
              ].contains(p.extension(e.path).toLowerCase()),
        )
        .toList();
    if (files.isEmpty) {
      throw StateError('No supported files found in this folder');
    }
    files.sort(
      (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
    );
    return File(
      await select('CHOOSE FILE', {
        for (final file in files) file.path: p.basename(file.path),
      }),
    );
  }

  Future<Package> unlock(File file) async {
    final envelope = await Package.envelope(file);
    encrypt = envelope['salt'] != '';
    final pass = encrypt ? await password(false) : '';
    progress('Checking package', 0, 0);
    return Package.load(file, pass);
  }

  Future<void> checkSpace(Map<String, int> sizes) async {
    if (!native) return;
    final used = <int, int>{};
    for (final e in sizes.entries) {
      final info = (await bridge.invokeMapMethod<String, dynamic>(
        'space',
        e.key,
      ))!;
      final id = info['volume'] as int;
      used[id] = (used[id] ?? 0) + e.value;
      if (info['write'] != true ||
          used[id]! + 16 * 1024 * 1024 > info['free']) {
        throw StateError(
          'Check drive and free space for ${e.key}. Need ${amount(used[id]!)} plus working space.',
        );
      }
    }
  }

  void progress(String text, int n, int max) {
    if (!mounted) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (n != 0 && n != max && now - lastTick < 180) return;
    if (max != total || n < done) started = now;
    lastTick = now;
    setState(() {
      stage = text;
      done = n;
      total = max;
    });
  }

  int lastDevice = 0;
  Future<void> checkpoint() async {
    do {
      if (cancel || !mounted) throw _Cancel();
      final now = DateTime.now().millisecondsSinceEpoch;
      if (native && now - lastDevice > 1200) {
        lastDevice = now;
        final state = await bridge.invokeMapMethod<String, dynamic>('status', {
          'text': paused ? 'Paused' : stage,
          'percent': total <= 0 ? -1 : (done * 100 ~/ total).clamp(0, 100),
          'paused': paused,
        });
        if (state != null &&
            state['charging'] == false &&
            (charging || state['battery'] > 0 && state['battery'] < 10)) {
          setState(() {
            paused = true;
            stage = 'Connect a charger to resume';
          });
        }
        if (state?['hot'] == true) {
          setState(() {
            paused = true;
            stage = 'Device too warm. Resume after cooling.';
          });
        }
      }
      if (paused) await Future<void>.delayed(const Duration(milliseconds: 350));
    } while (paused);
  }

  Future<bool> pair(String code) async {
    if (!mounted || cancel) return false;
    try {
      await confirm(
        'CHECK BOTH PHONES',
        'Pairing code   $code\n\nOnly continue if this exact number is shown on the other phone.',
        'CODES MATCH',
      );
      if (mounted) setState(() => connected = true);
      return true;
    } on _Cancel {
      return false;
    }
  }

  Future<void> send(LiveSource src) async {
    final ips = await addresses();
    if (ips.isEmpty) {
      throw StateError('Connect to local Wi-Fi or start a hotspot.');
    }
    final ip = ips.length == 1
        ? ips.first
        : await select('LOCAL WI-FI ADDRESS', {for (final i in ips) i: i});
    final session = await Sender.start(
      src,
      ip,
      pair,
      progress,
      manual: native,
      onManualClosed: () {
        if (mounted && !cancel) setState(() {});
      },
    );
    session.checkpoint = checkpoint;
    if (!mounted || cancel) {
      await session.close();
      throw _Cancel();
    }
    setState(() => sender = session);
    progress('Pair with the receiving phone', 0, 0);
    await session.completed.future;
    if (!session.finished) {
      throw StateError('Session ended. Pair again to resume.');
    }
    result = 'Receiver confirmed the restore.';
  }

  Future<void> export(TransferAction action) async {
    final wifi = action == TransferAction.send;
    final update = action == TransferAction.update;
    final pl = widget.playlist;
    List<Playlist>? selection;
    final available = store.getPlaylists().where((l) => !l.isSystem).toList();
    if (pl == null && !update && available.isNotEmpty) {
      final selected = await select('TRANSFER SCOPE', {
        'all': 'Entire library',
        'lists': 'Selected playlists',
      });
      if (selected == 'lists') {
        final chosen = <String>{};
        await sheet<bool>(
          'SELECT PLAYLISTS',
          (c, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: MediaQuery.sizeOf(c).height * .48,
                child: ListView.builder(
                  itemCount: available.length,
                  itemBuilder: (_, i) {
                    final l = available[i];
                    return toggle(
                      l.name,
                      chosen.contains(l.id),
                      (v) => set(() {
                        if (v) {
                          chosen.add(l.id);
                        } else {
                          chosen.remove(l.id);
                        }
                      }),
                    );
                  },
                ),
              ),
              next(c, 'CONTINUE', enabled: chosen.isNotEmpty),
            ],
          ),
        );
        selection = available.where((l) => chosen.contains(l.id)).toList();
      }
    }
    Package? previous;
    String? target;
    if (pl != null) {
      final type = await select('EXPORT PLAYLIST', {
        'native': 'MyMusic · playlist and settings',
        'bundle': 'MyMusic · include music files',
        'm3u': 'M3U8 · unencrypted local paths',
        'send': 'Send playlist over Wi-Fi',
      });
      if (type == 'm3u') {
        final dir = Directory(await folder('EXPORT M3U8'));
        final f = await exportM3u(pl, songs, dir);
        result = 'Saved ${f.path}\nSelect the same music root when importing.';
        return;
      }
      audio = type == 'bundle';
      if (type == 'send') action = TransferAction.send;
    }
    final direct = wifi || action == TransferAction.send;
    if (native &&
        direct &&
        !wifi &&
        await bridge.invokeMethod('network') != true) {
      throw StateError('Local network access required');
    }
    if (update) {
      final path = prefs.get('transfer.last') as String?;
      final file = path != null && await File(path).exists()
          ? File(path)
          : await pick();
      previous = await unlock(file);
      if (previous.data['kind'] == 'playlist' ||
          previous.data['origin'] != libraryId()) {
        throw StateError('Select a backup of this library');
      }
      audio = previous.data['kind'] == 'library';
      target = file.parent.path;
    }
    await options(
      exporting: true,
      individual: pl != null || selection != null,
      wifi: direct,
      update: update,
    );
    if (!direct) {
      target ??= await folder('BACKUP DESTINATION');
    }
    final pass = !direct && encrypt && !update ? await password(true) : '';
    if (songs.isEmpty) throw StateError('Wait for the library scan to finish');
    final snapshot = revision(songs);
    final src = await catalog(
      songs,
      progress: progress,
      playlist: pl,
      selection: selection,
      audio: audio,
      include: include,
      checkpoint: checkpoint,
    );
    final objects = obj(src.data['objects']);
    final added = objects.entries
        .where((e) => previous?.locations.containsKey(e.key) != true)
        .toList();
    final bytes = added.fold<int>(0, (v, e) => v + (e.value['size'] as int));
    final missing = src.data['missing'] as List;
    String changes = '';
    if (previous != null) {
      final old = rows(previous.data['playlists']);
      final signatures = {for (final l in old) l['id']: keyOf(l)};
      final changed = rows(
        src.data['playlists'],
      ).where((e) => signatures[e['id']] != keyOf(e)).length;
      final favorites = Set.from(
        src.data['favorites'] ?? [],
      ).difference(Set.from(previous.data['favorites'] ?? [])).length;
      final hashes = rows(
        previous.data['tracks'],
      ).map((t) => t['hash']).toSet();
      final addedSongs = rows(
        src.data['tracks'],
      ).where((t) => !hashes.contains(t['hash'])).length;
      changes =
          '\n$addedSongs new songs · $changed changed playlists · $favorites new favorites\nKeep all earlier volumes in this folder.';
    }
    await confirm(
      'REVIEW TRANSFER',
      '${src.data['tracks'].length} tracks · ${src.data['playlists'].length} playlists\n${amount(bytes)} of new files$changes\n${missing.isEmpty ? '' : '${missing.length} unavailable · ${missing.take(3).join(', ')}\n'}${direct ? 'Encrypted local Wi-Fi' : target}\n${direct
          ? ''
          : encrypt
          ? 'Password protected'
          : 'Unencrypted'}',
      direct ? 'PAIR PHONES' : 'SAVE BACKUP',
    );
    if (direct) {
      await send(src);
      return;
    }
    await checkSpace({target!: bytes + bytes ~/ 100});
    progress('Preparing backup', 0, bytes);
    if (prefs.containsKey('transfer.export')) {
      await confirm(
        'INCOMPLETE BACKUP',
        'Starting a new backup will replace the resume record. Previous partial files stay on the drive.',
        'START NEW',
      );
    }
    final out = await writeBackup(
      src,
      Directory(target),
      onStarted: (file, hash) => prefs.put('transfer.export', {
        'file': file.path,
        'digest': hash,
        'playlist': pl?.id,
        'selection': selection?.map((l) => l.id).toList(),
        'revision': snapshot,
      }),
      base: previous,
      progress: progress,
      password: pass,
      checkpoint: checkpoint,
      volumeBytes: split == 0 ? 1 << 54 : split * (1 << 30),
    );
    await prefs.delete('transfer.export');
    if (pl == null && selection == null) {
      await prefs.putAll({
        'transfer.last': out.path,
        'transfer.revision': snapshot,
        'transfer.date': DateTime.now().millisecondsSinceEpoch,
      });
      if (native) {
        await bridge.invokeMethod('dirty', revision(songs) != snapshot);
      }
    }
    result =
        'Verified backup saved\n${out.path}\nKeep the index and all numbered parts together.${missing.isEmpty ? '' : '\n${missing.length} unavailable tracks excluded.'}';
  }

  Future<void> consolidate() async {
    final src = await unlock(await pick());
    final dir = await folder('STANDALONE BACKUP');
    final size = obj(
      src.data['objects'],
    ).values.fold<int>(0, (n, e) => n + (e['size'] as int));
    await checkSpace({dir: size + size ~/ 100});
    await confirm(
      'MAKE STANDALONE',
      'Copy ${amount(size)} into an independent set of files. Keep all numbered parts together. ${encrypt ? 'Choose a password for the new copy.' : 'The new copy will be unencrypted.'}',
      'CREATE COPY',
    );
    final pass = encrypt ? await password(true) : '';
    final out = await writeBackup(
      src,
      Directory(dir),
      progress: progress,
      password: pass,
      checkpoint: checkpoint,
    );
    result = 'Standalone backup saved\n${out.path}';
  }

  Future<void> resumeExport() async {
    final job = obj(prefs.get('transfer.export'));
    final file = File(job['file']);
    final envelope = await Package.envelope(file);
    final pass = envelope['salt'] == '' ? '' : await password(false);
    final pack = await Package.load(file, pass, incomplete: true);
    final playlist = store
        .getPlaylists()
        .where((e) => e.id == job['playlist'])
        .firstOrNull;
    if (job['playlist'] != null && playlist == null) {
      throw StateError('The original playlist is unavailable');
    }
    final src = await catalog(
      songs,
      progress: progress,
      playlist: playlist,
      selection: job['selection'] == null
          ? null
          : store
                .getPlaylists()
                .where((e) => (job['selection'] as List).contains(e.id))
                .toList(),
      audio: true,
      checkpoint: checkpoint,
    );
    await confirm(
      'RESUME BACKUP',
      'Verify saved blocks and finish the original snapshot in ${file.parent.path}.',
      'RESUME',
    );
    final out = await completeBackup(
      pack,
      src,
      progress: progress,
      headerDigest: job['digest'],
      checkpoint: checkpoint,
    );
    await prefs.delete('transfer.export');
    if (playlist == null && job['selection'] == null) {
      await prefs.putAll({
        'transfer.last': out.path,
        'transfer.revision': job['revision'],
        'transfer.date': DateTime.now().millisecondsSinceEpoch,
      });
      if (native) {
        await bridge.invokeMethod('dirty', revision(songs) != job['revision']);
      }
    }
    result = 'Verified backup saved\n${out.path}';
  }

  Future<void> resolveConflicts(RestorePlan plan) async {
    final current = store.getPlaylists();
    Conflict? bulk;
    int replacements = 0;
    for (final pl in plan.lists) {
      final old = plan.existing(pl, current);
      if (old == null || !plan.conflicts.containsKey(pl['id'])) continue;
      final ids = List<String>.from(pl['songIds'])
          .map(
            (v) =>
                plan.matched[v] ??
                (plan.outputs[v] != null ? trackId(plan.outputs[v]!) : v),
          )
          .toList();
      final overlap = old.songIds.toSet().intersection(ids.toSet()).length;
      var choice = Conflict.both;
      bool all = false;
      if (bulk == null) {
        await sheet<bool>(
          'PLAYLIST CONFLICT',
          (c, set) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(old.name, style: heading),
              Text(
                '${old.songIds.length} existing · ${ids.length} incoming · $overlap shared\nIdentical imports are skipped.',
                style: body,
              ),
              for (final v in Conflict.values)
                ListTile(
                  onTap: () => set(() => choice = v),
                  title: Text(
                    [
                      'Keep both',
                      'Merge · append new songs in order',
                      'Replace existing',
                      'Skip import',
                    ][v.index],
                    style: body,
                  ),
                  trailing: choice == v ? const RetroIcon('check') : null,
                ),
              if (plan.conflicts.length > 1)
                toggle(
                  'Apply to remaining conflicts',
                  all,
                  (v) => set(() => all = v),
                ),
              next(c, 'CONTINUE'),
            ],
          ),
        );
        if (all) bulk = choice;
      }
      plan.conflicts[pl['id']] = bulk ?? choice;
      if ((bulk ?? choice) == Conflict.replace) replacements++;
    }
    if (replacements > 0) {
      await confirm(
        'CONFIRM REPLACEMENT',
        'Replace $replacements playlists?\n${plan.lists.where((e) => plan.conflicts[e['id']] == Conflict.replace).map((e) => e['name']).join('\n')}\nExisting order and artwork will be replaced.',
        'REPLACE',
      );
    }
  }

  Future<void> mapFolders(Source src) async {
    final roots = <String>{};
    for (final row in [
      ...rows(src.data['tracks']),
      ...rows(src.data['extras']),
    ]) {
      final parts = (row['path'] as String).split('/');
      for (var i = 1; i < parts.length; i++) {
        roots.add(parts.take(i).join('/'));
      }
    }
    if (mapping.isEmpty) mapping[''] = await folder('RESTORE INTO');
    while (true) {
      final option = await select('FOLDER MAPPING', {
        'go': 'Review destinations',
        'root': 'Default → ${mapping['']}',
        if (roots.isNotEmpty) 'change': 'Redirect a subfolder',
        for (final k in mapping.keys.where((s) => s.isNotEmpty))
          '$k/': '$k → ${mapping[k]}',
      });
      if (option == 'go') break;
      final rel = option == 'root'
          ? ''
          : option == 'change'
          ? await select('FOLDER TO REDIRECT', {for (final r in roots) r: r})
          : option.substring(0, option.length - 1);
      mapping[rel] = await folder(
        rel.isEmpty ? 'DEFAULT FOLDER' : 'DESTINATION FOR $rel',
      );
    }
  }

  Future<void> manualMatch(RestorePlan plan) async {
    final unresolved = plan.tracks
        .where(
          (t) =>
              !plan.matched.containsKey(t['id']) &&
              !plan.outputs.containsKey(t['id']),
        )
        .toList();
    final id = await select('UNAVAILABLE SONGS', {
      for (final t in unresolved) t['id']: '${t['title']} · ${t['path']}',
    });
    final item = unresolved.firstWhere((e) => e['id'] == id);
    var query = item['title'].toString().toLowerCase();
    final choice = await sheet<String>('LINK TO LOCAL SONG', (c, set) {
      final options = songs
          .where((s) => '${s.title} ${s.artist}'.toLowerCase().contains(query))
          .take(60);
      return Column(
        children: [
          TextFormField(
            initialValue: query,
            decoration: const InputDecoration(labelText: 'Search library'),
            onChanged: (v) => set(() => query = v.toLowerCase()),
          ),
          for (final song in options)
            ListTile(
              title: Text(song.title, style: body),
              subtitle: Text(song.uri, style: body),
              onTap: () => Navigator.pop(c, song.id),
            ),
        ],
      );
    });
    choices[id] = choice;
  }

  Future<void> restore(TransferAction action, {bool resume = false}) async {
    final saved = obj(prefs.get('transfer.job', defaultValue: {}));
    late Source src;
    final locate = action == TransferAction.locate;
    if (action == TransferAction.receive) {
      final code = await Navigator.of(
        context,
      ).push<String>(MaterialPageRoute(builder: (_) => const _Scan()));
      if (code == null) throw _Cancel();
      progress(code.length == 6 ? 'Finding nearby sender' : 'Connecting', 0, 0);
      receiver = await Receiver.connect(code, pair);
      src = receiver!;
    } else if (locate) {
      final missing = obj(prefs.get('transfer.pending', defaultValue: {}));
      src = LiveSource({
        'kind': 'playlist',
        'version': 1,
        'tracks': missing.values.toList(),
        'objects': {},
      }, {});
    } else {
      final list = action == TransferAction.importList;
      final file = resume ? File(saved['file']) : await pick(list: list);
      if (p.extension(file.path).toLowerCase() == '.m3u8') {
        src = await importM3u(
          file,
          Directory(await folder('MUSIC ROOT FOR PATHS', writable: false)),
        );
      } else {
        src = await unlock(file);
        if (list && src.data['kind'] != 'playlist') {
          throw StateError('Choose a playlist package');
        }
      }
    }
    if (!locate) {
      if (resume) {
        mapping.addAll(Map<String, String>.from(saved['folders']));
        optimize = saved['optimize'] == true;
      }
      await options(
        exporting: false,
        individual: src.data['kind'] == 'playlist',
      );
      if ((src.data['objects'] as Map).isNotEmpty) await mapFolders(src);
    }
    if (resume && saved['origin'] != src.data['origin']) {
      throw StateError('Reconnect the original sending library.');
    }
    if (!locate &&
        src.data['kind'] != 'library' &&
        !songs.any((s) => !s.isAsset) &&
        native) {
      if (await PermissionHelper.requestStoragePermission()) {
        await ref.read(libraryProvider.notifier).loadLibrary();
      }
    }
    late RestorePlan plan;
    while (true) {
      plan = RestorePlan(
        src,
        songs,
        mapping,
        include: include,
        chosen: choices,
        optimize: optimize,
      );
      await plan.prepare(progress, checkpoint: checkpoint);
      final answer = await sheet<String>(
        'REVIEW RESTORE',
        (c, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${plan.tracks.length} songs · ${plan.lists.length} playlists\n${plan.tasks.length} files to copy · ${plan.reused} reused\n${plan.unavailable} unresolved · ${plan.conflicts.length} playlist conflicts',
              style: body,
            ),
            if (plan.saved > 0) ...[
              ExpansionTile(
                title: Text('Review duplicate locations', style: body),
                children: [
                  for (final group in plan.duplicateGroups)
                    ListTile(
                      title: Text('Keep · ${group.first}', style: body),
                      subtitle: Text(group.skip(1).join('\n'), style: body),
                    ),
                ],
              ),
              Text(
                'Identical copies · ${amount(plan.saved)} potential savings',
                style: body,
              ),
              toggle('Optimize duplicate files', optimize, (v) {
                optimize = v;
                Navigator.pop(c, 'retry');
              }),
            ],
            for (final e in plan.requiredSpace.entries)
              Text('${amount(e.value)} → ${e.key}', style: body),
            if (plan.tasks.isNotEmpty)
              Text('Example\n${plan.tasks.first.path}', style: body),
            for (final line in plan.warnings.take(5)) Text(line, style: body),
            if (plan.unavailable > 0)
              TextButton(
                onPressed: () => Navigator.pop(c, 'match'),
                child: Text('LOCATE SONGS', style: heading),
              ),
            if (mapping.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.pop(c, 'map'),
                child: Text('EDIT FOLDERS', style: heading),
              ),
            RetroButton(
              label: 'CONTINUE',
              onPressed: () => Navigator.pop(c, 'go'),
            ),
          ],
        ),
      );
      if (answer == 'go') break;
      if (answer == 'match') await manualMatch(plan);
      if (answer == 'map') await mapFolders(src);
    }
    if (include.contains('playlists')) await resolveConflicts(plan);
    await checkSpace(plan.requiredSpace);
    if (src is Package || src is Receiver) {
      if (!resume && saved.isNotEmpty && saved['id'] != plan.job) {
        await confirm(
          'PENDING RESTORE',
          'Replace the previous resume record? Verified music will remain unchanged.',
          'REPLACE RECORD',
        );
      }
      await prefs.put('transfer.job', {
        'file': src is Package ? src.file.path : null,
        'folders': Map.of(mapping),
        'origin': src.data['origin'],
        'optimize': optimize,
        'id': plan.job,
      });
    }
    while (true) {
      try {
        await plan.transfer(progress, checkpoint);
        if (plan.failures.isEmpty) break;
      } on _Cancel {
        rethrow;
      } catch (e) {
        plan.failures.add(e.toString());
      }
      final next = await select(
        '${plan.verified.length} VERIFIED · ${plan.failures.first}',
        {
          'retry': 'Retry failed files',
          'partial': 'Restore available songs',
          'later': 'Continue later',
        },
      );
      if (next == 'later') throw _Cancel();
      if (next == 'partial') break;
    }
    if (plan.failures.isNotEmpty || plan.unavailable > 0) {
      await confirm(
        'PARTIAL RESTORE',
        'Unavailable entries will keep their positions. You can reconnect them later.',
        'RESTORE AVAILABLE',
      );
    }
    await checkpoint();
    setState(() => committing = true);
    progress('Updating library', 0, 0);
    final supported =
        include.contains('spatial') &&
        (await SpatialAudioService().queryCapabilities())
            .isSpatializerAvailable;
    final handler = ref.read(audioHandlerProvider);
    final defer = handler.currentSong != null;
    final missing = await plan.commit(
      spatialSupported: supported,
      deferQueue: defer,
    );
    if (plan.failures.isEmpty && (src is Package || src is Receiver)) {
      await prefs.delete('transfer.job');
    }
    if (receiver != null) {
      try {
        await receiver!.finish();
      } catch (_) {
        plan.warnings.add('Sender did not receive confirmation');
      }
    }
    if (!mounted) return;
    await ref.read(playlistProvider.notifier).loadPlaylists();
    if (!mounted) return;
    await ref.read(libraryProvider.notifier).loadLibrary();
    if (!mounted) return;
    ref.invalidate(recentlyPlayedProvider);
    result =
        '${plan.verified.length} verified files · ${plan.reused} reused\n$missing unavailable · ${plan.failures.length} failed\n${[...plan.failures, ...plan.warnings].take(8).join('\n')}\nRestored settings and paused queue apply on the next app start.';
  }

  Future<void> run(TransferAction action, {bool resume = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      paused = cancel = committing = connected = encrypt = optimize = false;
      audio = true;
      total = done = lastTick = 0;
      stage = 'Preparing';
      result = '';
      mapping.clear();
      choices.clear();
      include
        ..clear()
        ..addAll(defaults);
      if (!store.isOnboardingCompleted()) include.add('appearance');
    });
    try {
      if (native) {
        if ([TransferAction.send, TransferAction.receive].contains(action) &&
            await bridge.invokeMethod('network') != true) {
          throw StateError('Local network access required');
        }
        await PermissionHelper.requestNotificationPermission();
        bridge.setMethodCallHandler((call) async {
          if (call.method == 'timeout') cancel = true;
          if (call.method == 'toggle' && mounted && !committing) {
            setState(() => paused = !paused);
          }
        });
        await bridge.invokeMethod('start');
      }
      if (action == TransferAction.consolidate) {
        await consolidate();
        return;
      }
      if (action == TransferAction.backup ||
          action == TransferAction.send ||
          action == TransferAction.update) {
        if (!store.isOnboardingCompleted() && !songs.any((s) => !s.isAsset)) {
          throw StateError(
            'Finish setup before sending or exporting your library.',
          );
        }
      }
      if (widget.playlist == null &&
          action != TransferAction.receive &&
          action != TransferAction.restore &&
          action != TransferAction.importList &&
          songs.isEmpty) {
        throw StateError('Scan your music library first');
      }
      if ([
        TransferAction.backup,
        TransferAction.update,
        TransferAction.send,
        TransferAction.playlist,
      ].contains(action)) {
        if (resume) {
          await resumeExport();
        } else {
          await export(action);
        }
      } else {
        await restore(action, resume: resume);
      }
    } on _Cancel {
      result = '';
    } on SocketException {
      result =
          'Connection lost. Connect both phones to the same Wi-Fi or join one phone’s hotspot. '
          'Keep Send music open and scan a fresh pairing code.';
    } catch (e) {
      result = 'Could not complete transfer\n$e';
    } finally {
      await sender?.close();
      await receiver?.close();
      if (native) {
        bridge.setMethodCallHandler(null);
        try {
          await bridge.invokeMethod('stop');
        } catch (_) {}
      }
      sender = null;
      receiver = null;
      if (mounted) {
        setState(() {
          busy = false;
          cancel = false;
        });
      }
    }
  }

  Future<void> reminder() async {
    try {
      final days = int.parse(
        await select('BACKUP REMINDERS', {
          '0': 'Off',
          '7': 'Weekly when changed',
          '30': 'Monthly when changed',
        }),
      );
      if (days != 0 &&
          !await PermissionHelper.requestNotificationPermission()) {
        throw StateError('Allow notifications for reminders');
      }
      await prefs.put('transfer.days', days);
      if (native && days == 0) await bridge.invokeMethod('reminder', 0);
      await BackupMaintenance.start();
      if (days != 0 &&
          prefs.containsKey('transfer.last') &&
          revision(songs) != prefs.get('transfer.revision')) {
        BackupMaintenance.markChanged();
      }
      if (mounted) setState(() {});
    } on _Cancel {
      return;
    } catch (e) {
      if (mounted) setState(() => result = e.toString());
    }
  }

  Future<void> interrupt() async {
    if (committing) return;
    try {
      await confirm(
        'STOP TRANSFER?',
        'Verified music stays on this device. Reopen the same backup or pair again to resume.',
        'CONTINUE LATER',
      );
      cancel = true;
      await sender?.close();
      await receiver?.close();
    } on _Cancel {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final progressValue = total > 0 ? (done / total).clamp(0.0, 1.0) : null;
    final bytes =
        stage.startsWith('Copying') ||
        stage.startsWith('Writing') ||
        stage.startsWith('Verified') ||
        stage == 'Sending';
    final speed = done * 1000 / ((lastTick - started).clamp(1, 1 << 52));
    final days = prefs.get('transfer.days', defaultValue: 0);
    final job = prefs.get('transfer.job');
    final missing = prefs.get('transfer.pending', defaultValue: {}) as Map;
    final last = prefs.get('transfer.last');
    final pl = widget.playlist;
    return PopScope(
      canPop: !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) interrupt();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            pl == null ? 'BACKUP & TRANSFER' : 'EXPORT PLAYLIST',
            style: heading,
          ),
          leading: IconButton(
            tooltip: 'Back',
            icon: const RetroIcon('arrow_left'),
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  if (busy) ...[
                    title(paused ? 'PAUSED' : stage.toUpperCase()),
                    if (sender != null && !connected) ...[
                      Center(
                        child: QrImageView(
                          data: sender!.code,
                          size: 246,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      if (sender!.manualCode case final digits?) ...[
                        const SizedBox(height: 12),
                        Center(child: Text('MANUAL PAIRING CODE', style: body)),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            '${digits.substring(0, 3)} ${digits.substring(3)}',
                            style: Theme.of(
                              context,
                            ).textTheme.titleLarge?.copyWith(letterSpacing: 3),
                            semanticsLabel: digits.split('').join(' '),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        sender!.manualCode == null
                            ? 'Scan this QR code in Receive on the other phone.'
                            : 'Open Receive on the other phone. Scan the QR or enter the six digits within 10 minutes.',
                        style: body,
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (progressValue != null)
                      Semantics(
                        label: stage,
                        value: '${(progressValue * 100).round()}%',
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: progressValue),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          builder: (_, value, _) => LinearProgressIndicator(
                            minHeight: 10,
                            value: value,
                          ),
                        ),
                      ),
                    if (total > 0)
                      Text(
                        bytes
                            ? '${amount(done)} / ${amount(total)}'
                            : '$done / $total',
                        style: body,
                      ),
                    if (bytes &&
                        speed > 0 &&
                        lastTick - started > 4000 &&
                        !paused)
                      Text(
                        '${amount(speed.round())}/s · ${((total - done) / speed / 60).ceil()} min remaining',
                        style: body,
                      ),
                    const SizedBox(height: 20),
                    if (!committing)
                      Row(
                        children: [
                          Expanded(
                            child: RetroButton(
                              label: paused ? 'RESUME' : 'PAUSE',
                              onPressed: () => setState(() => paused = !paused),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: RetroButton(
                              label: 'STOP',
                              onPressed: interrupt,
                            ),
                          ),
                        ],
                      ),
                  ] else ...[
                    if (result.isNotEmpty)
                      Container(
                        decoration: BoxDecoration(
                          border: context.retro.border,
                          color: context.retro.cardColor,
                        ),
                        padding: const EdgeInsets.all(14),
                        child: SelectableText(result, style: body),
                      ),
                    if (pl != null) ...[
                      title(pl.name),
                      RetroButton(
                        label: 'EXPORT PLAYLIST',
                        onPressed: () => run(TransferAction.playlist),
                      ),
                    ] else ...[
                      if (prefs.containsKey('transfer.export'))
                        item(
                          'Resume backup',
                          'Verify completed parts and continue',
                          'repeat',
                          () => run(TransferAction.backup, resume: true),
                        ),
                      if (job is Map) ...[
                        title('INCOMPLETE TRANSFER'),
                        group([
                          item(
                            'Resume',
                            job['file'] ?? 'Pair with the sender again',
                            'repeat',
                            () => run(
                              job['file'] == null
                                  ? TransferAction.receive
                                  : TransferAction.restore,
                              resume: true,
                            ),
                          ),
                          item(
                            'Discard saved job',
                            'Keep verified library files',
                            'close',
                            () async {
                              try {
                                await confirm(
                                  'DISCARD PROGRESS?',
                                  'Remove resume information? Verified songs will stay.',
                                  'DISCARD',
                                );
                                await prefs.delete('transfer.job');
                                if (mounted) setState(() {});
                              } on _Cancel {
                                return;
                              }
                            },
                          ),
                        ]),
                      ],
                      title('DEVICE TRANSFER'),
                      Text(
                        'Connect both phones to the same Wi-Fi or hotspot. No internet required.',
                        style: body,
                      ),
                      const SizedBox(height: 12),
                      group([
                        item(
                          'Send music',
                          'Pair with a new phone',
                          'share',
                          () => run(TransferAction.send),
                        ),
                        item(
                          'Receive',
                          'Scan a pairing code',
                          'arrow_down',
                          () => run(TransferAction.receive),
                        ),
                      ]),
                      title('BACKUP FILES'),
                      group([
                        item(
                          'Create backup',
                          'Full library or data only',
                          'folder',
                          () => run(TransferAction.backup),
                        ),
                        if (last != null)
                          item(
                            'Update backup',
                            p.basename(last),
                            'repeat',
                            () => run(TransferAction.update),
                          ),
                        item(
                          'Make standalone copy',
                          'Combine an incremental backup and its earlier parts',
                          'folder',
                          () => run(TransferAction.consolidate),
                        ),
                        item(
                          'Restore backup',
                          'Choose a local .mymusic file',
                          'arrow_down',
                          () => run(TransferAction.restore),
                        ),
                        item(
                          'Import playlist',
                          'MyMusic or M3U8',
                          'music',
                          () => run(TransferAction.importList),
                        ),
                        if (missing.isNotEmpty)
                          item(
                            'Locate missing songs',
                            '${missing.length} unavailable',
                            'search',
                            () => run(TransferAction.locate),
                          ),
                      ]),
                      title('PREFERENCES'),
                      group([
                        item(
                          'Backup reminders',
                          days == 0 ? 'Off' : 'Every $days days when changed',
                          'clock',
                          reminder,
                        ),
                      ]),
                      toggle(
                        'Only while charging',
                        charging,
                        (v) => setState(() => charging = v),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Scan extends StatefulWidget {
  const _Scan();
  @override
  State<_Scan> createState() => _ScanState();
}

class _ScanState extends State<_Scan> {
  bool read = false;
  String pasted = '';
  void submit() {
    if (read || pasted.length != 6) return;
    read = true;
    Navigator.pop(context, pasted);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pair phones')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: MobileScanner(
              onDetect: (capture) {
                final value = capture.barcodes.firstOrNull?.rawValue;
                if (!read && value != null && value.startsWith('mymusic://')) {
                  read = true;
                  Navigator.pop(context, value);
                }
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                TextInputFormatter.withFunction((oldValue, newValue) {
                  final value = newValue.text.trim();
                  // Support pasting links from older versions without displaying the bearer token.
                  if (value.startsWith('mymusic://')) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && !read) {
                        read = true;
                        Navigator.pop(context, value);
                      }
                    });
                    return oldValue;
                  }
                  final digits = value.replaceAll(' ', '');
                  if (!RegExp(r'^[0-9]{0,6}$').hasMatch(digits)) {
                    return oldValue;
                  }
                  if (digits == newValue.text) return newValue;
                  return TextEditingValue(
                    text: digits,
                    selection: TextSelection.collapsed(offset: digits.length),
                  );
                }),
              ],
              enableSuggestions: false,
              autocorrect: false,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(letterSpacing: 4),
              decoration: const InputDecoration(
                labelText: '6-digit pairing code',
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintText: '000000',
              ),
              onChanged: (v) => setState(() => pasted = v),
              onSubmitted: (_) => submit(),
            ),
          ),
          RetroButton(
            label: 'CONNECT',
            onPressed: pasted.length == 6 ? submit : null,
          ),
        ],
      ),
    ),
  );
}
