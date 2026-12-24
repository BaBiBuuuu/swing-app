// DD-003-043 動画の画面（FR-003-021, FR-003-030, FR-003-031）
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../app/analysis_service.dart';
import '../core/swing/swing.dart';
import 'common.dart';
import 'skeleton_painter.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage(
    this.service,
    this.result, {
    super.key,
    this.swing = 0,
    this.phase,
  });

  final AnalysisService service;
  final RecordingResult result;
  final int swing;
  final Phase? phase;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage>
    with SingleTickerProviderStateMixin {
  late RecordingResult _result = widget.result;
  late int _swing = widget.swing;
  late final VideoPlayerController _video = VideoPlayerController.file(
    widget.service.store.videoFile(widget.result.recording),
  );
  late final Ticker _ticker = createTicker((_) => _follow());
  String? _videoError;
  double _t = 0;
  double _speed = 0.25;
  bool _asking = false;
  bool _seeking = false;
  double? _nextSeek;

  static const _speeds = [
    (0.125, '1/8'),
    (0.25, '1/4'),
    (0.5, '1/2'),
    (1.0, '等速'),
  ];

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final swings = _result.report.swings;
    final first = swings.isEmpty
        ? 0.0
        : swings[_swing].swing[widget.phase ?? Phase.address] ??
              swings[_swing].swing.start;
    _t = first < 0 ? 0 : first;
    try {
      await _video.initialize();
      await _video.setVolume(0);
      await _seek(_t);
    } catch (e) {
      _videoError = '動画を表示できません。骨格だけを表示します。';
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _video.dispose();
    super.dispose();
  }

  double get _end => _result.recording.video.durationSec;
  bool get _playing => _ticker.isActive;

  /// 再生中、動画の実際の位置に骨格を合わせる。
  Future<void> _follow() async {
    if (_asking) return;
    _asking = true;
    try {
      final p = await _video.position;
      if (!mounted || p == null || !_playing) return;
      setState(() => _t = p.inMicroseconds / 1e6);
      if (_t >= _end - 0.02) await _pause();
    } finally {
      _asking = false;
    }
  }

  Future<void> _play() async {
    if (!_video.value.isInitialized) return;
    if (_t >= _end - 0.05) await _seek(0);
    await _video.play();
    await _video.setPlaybackSpeed(_speed);
    if (!mounted) return;
    setState(() {
      if (!_ticker.isActive) _ticker.start();
    });
  }

  Future<void> _pause() async {
    _ticker.stop();
    if (_video.value.isInitialized) await _video.pause();
    if (mounted) setState(() {});
  }

  /// 続けて動かしたときは、最後の位置だけへ移る。
  Future<void> _seek(double t) async {
    setState(() => _t = t.clamp(0, _end));
    if (!_video.value.isInitialized) return;
    _nextSeek = _t;
    if (_seeking) return;
    _seeking = true;
    try {
      while (_nextSeek != null) {
        final to = _nextSeek!;
        _nextSeek = null;
        await _video.seekTo(Duration(microseconds: (to * 1e6).round()));
      }
    } finally {
      _seeking = false;
    }
  }

  Future<void> _step(int by) async {
    await _pause();
    final f = _result.report.series.frames;
    if (f.isEmpty) return;
    final i = (_result.report.series.indexAt(_t) + by).clamp(0, f.length - 1);
    await _seek(f[i].t);
  }

  Future<void> _jump(double t) async {
    await _pause();
    await _seek(t);
  }

  Future<void> _edit(Phase? phase) async {
    try {
      final next = await widget.service.editPhase(
        _result,
        _swing,
        phase: phase,
        time: phase == null ? null : _t,
      );
      if (!mounted) return;
      setState(() => _result = next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            phase == null ? '自動の位置に戻しました' : '${phase.label}を直して計算し直しました',
          ),
        ),
      );
    } on PhaseOrderException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) await showFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final series = _result.report.series;
    final swings = _result.report.swings;
    final i = series.indexAt(_t);
    final frame = i < 0 ? null : series.frames[i];
    final shown = frame != null && (frame.t - _t).abs() < 0.1 ? frame : null;
    final current = swings.isEmpty ? null : swings[_swing].swing;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) Navigator.pop(context, _result);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: const Text('動画で見る')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: series.aspect,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_video.value.isInitialized)
                          VideoPlayer(_video)
                        else if (_videoError != null)
                          Align(
                            alignment: Alignment.topCenter,
                            child: Text(
                              _videoError!,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                        CustomPaint(
                          painter: SkeletonPainter(shown, series.aspect),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Slider(
                      value: _t.clamp(0, _end),
                      max: _end,
                      onChangeStart: (_) => _pause(),
                      onChanged: _seek,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton.filledTonal(
                          tooltip: '1 コマ戻る',
                          onPressed: () => _step(-1),
                          icon: const Icon(Icons.skip_previous),
                        ),
                        IconButton.filled(
                          tooltip: _playing ? '止める' : '再生',
                          iconSize: 32,
                          onPressed: _playing ? _pause : _play,
                          icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                        ),
                        IconButton.filledTonal(
                          tooltip: '1 コマ進む',
                          onPressed: () => _step(1),
                          icon: const Icon(Icons.skip_next),
                        ),
                        DropdownButton<double>(
                          value: _speed,
                          items: [
                            for (final (v, label) in _speeds)
                              DropdownMenuItem(value: v, child: Text(label)),
                          ],
                          onChanged: (v) {
                            setState(() => _speed = v!);
                            if (_playing) _video.setPlaybackSpeed(v!);
                          },
                        ),
                        Text('${_t.toStringAsFixed(2)} 秒'),
                      ],
                    ),
                    if (swings.length > 1)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var k = 0; k < swings.length; k++)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text('${k + 1} 回目'),
                                  selected: k == _swing,
                                  onSelected: (_) {
                                    setState(() => _swing = k);
                                    _jump(swings[k].swing.start.clamp(0, _end));
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (current != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          for (final p in Phase.values)
                            Expanded(
                              child: _PhaseButton(
                                p,
                                time: current[p],
                                manual: current.isManual(p),
                                onTap: current[p] == null
                                    ? null
                                    : () => _jump(current[p]!),
                              ),
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: PopupMenuButton<Phase>(
                              onSelected: _edit,
                              itemBuilder: (_) => [
                                for (final p in Phase.values)
                                  PopupMenuItem(
                                    value: p,
                                    child: Text('ここを${p.label}にする'),
                                  ),
                              ],
                              child: const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  '位置がずれているときは直す',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: goodColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (current.manual.isNotEmpty)
                            TextButton(
                              onPressed: () => _edit(null),
                              child: const Text('自動に戻す'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhaseButton extends StatelessWidget {
  const _PhaseButton(
    this.phase, {
    required this.time,
    required this.manual,
    required this.onTap,
  });
  final Phase phase;
  final double? time;
  final bool manual;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: FilledButton.tonal(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: EdgeInsets.zero,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            child: Text(phase.label, style: const TextStyle(fontSize: 14)),
          ),
          Text(
            time == null
                ? '未検出'
                : '${time!.toStringAsFixed(2)}${manual ? ' 手直し' : ''}',
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    ),
  );
}
