// DD-003-042 解析の進み具合（FR-003-016）
import 'package:material_ui/material_ui.dart';

import '../app/analysis_service.dart';
import '../data/recording.dart';
import 'common.dart';

/// 中止・失敗なら value は null。
class RecordingResultOrNull {
  const RecordingResultOrNull(this.value);
  final RecordingResult? value;
}

class AnalyzingPage extends StatefulWidget {
  const AnalyzingPage(this.service, this.recording, {super.key});
  final AnalysisService service;
  final Recording recording;

  @override
  State<AnalyzingPage> createState() => _AnalyzingPageState();
}

class _AnalyzingPageState extends State<AnalyzingPage> {
  double _progress = 0;
  bool _cancelling = false;
  final _watch = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    RecordingResult? result;
    try {
      result = await widget.service.analyze(
        widget.recording,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
    } catch (e) {
      if (mounted) await showFailure(context, e);
    }
    if (mounted) Navigator.pop(context, RecordingResultOrNull(result));
  }

  String get _left {
    final t = _watch.elapsed.inSeconds;
    if (_progress < 0.05 || t < 3) return '残り時間を計算しています';
    final s = (t / _progress * (1 - _progress)).round();
    return s < 60 ? '残り 約 $s 秒' : '残り 約 ${(s / 60).ceil()} 分';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(_progress * 100).round()} %',
                style: const TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _progress, minHeight: 12),
              const SizedBox(height: 16),
              const Text('体の動きを 1 コマずつ調べています'),
              Text(_left, style: const TextStyle(color: mutedColor)),
              const SizedBox(height: 32),
              const Text(
                '終わるまで、このアプリを開いたままにしてください。\n途中で閉じても動画は残ります。',
                textAlign: TextAlign.center,
                style: TextStyle(color: mutedColor),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: _cancelling
                    ? null
                    : () {
                        setState(() => _cancelling = true);
                        widget.service.device.cancelAnalyze();
                      },
                child: Text(_cancelling ? '中止しています' : '中止する'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
