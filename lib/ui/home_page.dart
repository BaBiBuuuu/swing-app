// DD-003-040 はじめの画面と履歴（FR-003-040, FR-003-041）
import 'package:material_ui/material_ui.dart';

import '../core/swing/swing.dart';
import '../data/recording.dart';
import '../data/recording_store.dart';
import '../data/settings.dart';
import 'analyzing_page.dart';
import 'app.dart';
import 'common.dart';
import 'result_page.dart';
import 'settings_page.dart';
import 'setup_page.dart';

class HomePage extends StatefulWidget {
  const HomePage(this.services, {super.key});
  final Services services;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<StoredItem>? _items;
  AppSettings _settings = const AppSettings();
  bool _busy = false;

  Services get _s => widget.services;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final settings = await _s.settings.load();
    final items = await _s.analysis.store.list();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _items = items;
    });
    final problem = _s.settings.problem;
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
    }
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => SettingsPage(_s.settings)),
    );
    await _reload();
  }

  /// 撮影か取り込み → 解析 → 結果。操作は撮影の開始だけ（NFR-003-022）。
  Future<void> _start({required bool camera}) async {
    if (_settings.heightCm == null) {
      await _openSettings();
      if (!mounted || _settings.heightCm == null) return;
    }
    final view = await Navigator.push(
      context,
      MaterialPageRoute<CameraView>(builder: (_) => SetupPage(camera: camera)),
    );
    if (view == null || !mounted) return;
    setState(() => _busy = true);
    Recording? r;
    try {
      r = camera
          ? await _s.analysis.capture(view, _settings)
          : await _s.analysis.importVideo(view, _settings);
    } catch (e) {
      if (mounted) await showFailure(context, e);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (r != null) await _analyze(r);
    await _reload();
  }

  Future<void> _analyze(Recording r) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute<RecordingResultOrNull>(
        builder: (_) => AnalyzingPage(_s.analysis, r),
      ),
    );
    if (result?.value == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ResultPage(_s.analysis, result!.value!),
      ),
    );
  }

  Future<void> _open(StoredRecording item) async {
    try {
      final result = await _s.analysis.open(item);
      if (!mounted) return;
      if (result == null) {
        await _analyze(item.recording);
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ResultPage(_s.analysis, result),
          ),
        );
      }
    } on FormatException {
      // 骨格の記録が読めないときは、動画から作り直す
      if (mounted) await _analyze(item.recording);
    } catch (e) {
      if (mounted) await showFailure(context, e);
    }
    if (mounted) await _reload();
  }

  Future<void> _delete(StoredItem item) async {
    final what = item is StoredRecording
        ? '${formatDate(item.recording.createdAt)}・${item.recording.view.label}の動画と解析結果'
        : '読めない収録（${item.id}）';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('削除しますか？'),
        content: Text('$whatを消します。元に戻せません。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('削除する', style: TextStyle(color: fixColor)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _s.analysis.store.delete(item.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('スイング解析'),
        actions: [
          IconButton(
            tooltip: '設定',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _busy || items == null
                ? null
                : () => _start(camera: true),
            icon: const Icon(Icons.videocam, size: 28),
            label: const Text('撮影する'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(84),
              textStyle: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy || items == null
                ? null
                : () => _start(camera: false),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('写真ライブラリの動画を解析する'),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          const SizedBox(height: 8),
          const SectionTitle('これまでの記録'),
          if (items != null && items.isEmpty)
            const Panel(
              child: Text('まだ記録がありません。\n「撮影する」を押すと、撮る向きと iPhone の置き方を案内します。'),
            ),
          for (final item in items ?? const <StoredItem>[])
            switch (item) {
              StoredRecording() => _RecordingTile(
                item,
                onTap: () => _open(item),
                onDelete: () => _delete(item),
              ),
              UnreadableRecording() => Panel(
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: fixColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '読めません: ${item.reason}\n（ファイルは残しています。${item.id}）',
                      ),
                    ),
                    IconButton(
                      tooltip: '削除',
                      onPressed: () => _delete(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            },
        ],
      ),
    );
  }
}

class _RecordingTile extends StatelessWidget {
  const _RecordingTile(
    this.item, {
    required this.onTap,
    required this.onDelete,
  });
  final StoredRecording item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final a = item.analysis;
    final String status;
    if (item.analysisError != null) {
      status = '解析結果を読めません。開くと計算し直します';
    } else if (a == null) {
      status = 'まだ解析していません。開くと解析します';
    } else if (a.swings.isEmpty) {
      status = '素振りが見つかりませんでした';
    } else {
      status =
          '素振り ${a.swings.length} 回・${a.topIssue == null ? '直すところなし' : '最優先: ${a.topIssue}'}';
    }
    return Panel(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatDate(item.recording.createdAt)}　${item.recording.view.label}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(status, style: const TextStyle(color: mutedColor)),
              ],
            ),
          ),
          IconButton(
            tooltip: '削除',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline, color: mutedColor),
          ),
        ],
      ),
    );
  }
}
