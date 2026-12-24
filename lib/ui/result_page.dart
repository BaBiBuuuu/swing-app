// DD-003-042 結果の画面
// （FR-003-015, FR-003-023, FR-003-025, FR-003-026, FR-003-042, FR-003-043）
import 'package:material_ui/material_ui.dart';

import '../app/analysis_service.dart';
import '../core/advice/advice.dart';
import '../core/advice/metrics.dart';
import '../core/pose/pose_quality.dart';
import '../core/swing/swing.dart';
import 'common.dart';
import 'player_page.dart';

class ResultPage extends StatefulWidget {
  const ResultPage(this.service, this.initial, {super.key});
  final AnalysisService service;
  final RecordingResult initial;

  @override
  State<ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<ResultPage> {
  late RecordingResult _result = widget.initial;

  Future<void> _openPlayer([int swing = 0, Phase? phase]) async {
    final next = await Navigator.push(
      context,
      MaterialPageRoute<RecordingResult>(
        builder: (_) =>
            PlayerPage(widget.service, _result, swing: swing, phase: phase),
      ),
    );
    if (next != null && mounted) setState(() => _result = next);
  }

  Future<void> _share() async {
    final store = widget.service.store;
    final r = _result.recording;
    try {
      await widget.service.device.share([
        store.videoFile(r).path,
        store.analysisFile(r.id).path,
        store.poseFile(r.id).path,
      ]);
    } catch (e) {
      if (mounted) await showFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _result.report;
    final top = report.top;
    List<MetricSummary> pick(Verdict v) => [
      for (final m in report.summary)
        if (m.verdict == v && m != top) m,
    ];
    final fixes = pick(Verdict.fix);
    final goods = pick(Verdict.good);
    final unknowns = pick(Verdict.unknown);
    final n = report.swings.length;

    return Scaffold(
      appBar: AppBar(
        title: Text('${_result.recording.view.label}・素振り $n 回'),
        actions: [
          IconButton(
            tooltip: '書き出す',
            onPressed: _share,
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (report.noSwing case final reason?)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reason.message,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(reason.remedy),
                ],
              ),
            )
          else if (top != null)
            _TopIssue(top)
          else
            Panel(
              color: const Color(0xFFE8F5E9),
              child: Text(
                '測れた範囲では、直すところは見つかりませんでした。'
                '${unknowns.isEmpty ? '' : 'もう一方の向きからも撮ると、ほかの点が分かります。'}',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          FilledButton.icon(
            onPressed: _openPlayer,
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('動画で見る'),
          ),
          const SizedBox(height: 12),
          if (fixes.isNotEmpty) ...[
            const SectionTitle('ほかに直すところ', color: fixColor),
            for (final m in fixes) _FixPanel(m, _result.changes[m.kind]),
          ],
          if (n > 0 && goods.isNotEmpty) ...[
            const SectionTitle('良いところ', color: goodColor),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final m in goods)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.check_circle, color: goodColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.kind.label}: ${praiseTexts[m.kind]}'),
                                _Change(m, _result.changes[m.kind]),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (n > 0 && unknowns.isNotEmpty) ...[
            const SectionTitle('測れなかったもの', color: mutedColor),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final m in unknowns)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${m.kind.label}: ${m.reason}'),
                    ),
                ],
              ),
            ),
          ],
          if (n > 0) const SectionTitle('素振りごとの値'),
          for (var i = 0; i < n; i++)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${i + 1} 回目',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _openPlayer(i),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('見る'),
                      ),
                    ],
                  ),
                  for (final m in report.swings[i].metrics)
                    if (m.value != null) _MetricRow(m),
                  if (report.swings[i].rotation case final r?)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '参考値（1 台では誤差が大きい）: トップまでの回旋 '
                        '骨盤 ${r.pelvis.round()} 度・胸 ${r.chest.round()} 度',
                        style: const TextStyle(fontSize: 14, color: mutedColor),
                      ),
                    ),
                ],
              ),
            ),
          const SectionTitle('骨格推定の品質', color: mutedColor),
          _QualityPanel(_result),
        ],
      ),
    );
  }
}

class _TopIssue extends StatelessWidget {
  const _TopIssue(this.m);
  final MetricSummary m;

  @override
  Widget build(BuildContext context) {
    final text = adviceTexts[m.fault]!;
    return Panel(
      color: const Color(0xFFFFF3E0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'まずはこれを直す（${m.measuredCount} 回中 ${m.fixCount} 回）',
            style: const TextStyle(
              color: fixColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text.what,
            style: const TextStyle(
              fontSize: 22,
              height: 1.35,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(text.why),
          const SizedBox(height: 12),
          _Drill(text.drill),
        ],
      ),
    );
  }
}

class _Drill extends StatelessWidget {
  const _Drill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('練習', style: TextStyle(fontWeight: FontWeight.bold)),
        Text(text),
      ],
    ),
  );
}

class _FixPanel extends StatelessWidget {
  const _FixPanel(this.m, this.change);
  final MetricSummary m;
  final MetricChange? change;

  @override
  Widget build(BuildContext context) {
    final text = adviceTexts[m.fault]!;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${text.what}（${m.measuredCount} 回中 ${m.fixCount} 回）',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(text.why),
          _Change(m, change),
          const SizedBox(height: 8),
          Text('練習: ${text.drill}'),
        ],
      ),
    );
  }
}

/// 前回との差。
class _Change extends StatelessWidget {
  const _Change(this.m, this.change);
  final MetricSummary m;
  final MetricChange? change;

  @override
  Widget build(BuildContext context) {
    final c = change;
    if (c == null || m.median == null) return const SizedBox.shrink();
    final (label, color) = switch (c.trend) {
      Trend.better => ('良くなった', goodColor),
      Trend.same => ('変わらず', mutedColor),
      Trend.worse => ('遠ざかった', fixColor),
    };
    final u = m.kind.unit;
    return Text(
      '前回 ${c.previous.toStringAsFixed(1)}$u → 今回 ${m.median!.toStringAsFixed(1)}$u（$label）',
      style: TextStyle(fontSize: 14, color: color),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow(this.m);
  final Metric m;

  @override
  Widget build(BuildContext context) {
    final fix = m.verdict == Verdict.fix;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            fix ? Icons.error_outline : Icons.check,
            color: fix ? fixColor : goodColor,
            size: 20,
            semanticLabel: fix ? '直す' : '良い',
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${m.kind.label}: ${m.display}'),
                Text(
                  '目安 ${m.kind.target}${m.note.isEmpty ? '' : '。${m.note}'}',
                  style: const TextStyle(fontSize: 13, color: mutedColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QualityPanel extends StatelessWidget {
  const _QualityPanel(this.result);
  final RecordingResult result;

  @override
  Widget build(BuildContext context) {
    final q = result.report.quality;
    final v = result.recording.video;
    final (label, color) = switch (q.level) {
      QualityLevel.good => ('良い', goodColor),
      QualityLevel.fair => ('ふつう', mutedColor),
      QualityLevel.poor => ('悪い。明るさと、全身が入っているかを確かめてください', fixColor),
    };
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          Text(
            '関節を推定できた割合 ${(q.measuredRatio * 100).toStringAsFixed(1)} %・'
            '補った割合 ${(q.filledRatio * 100).toStringAsFixed(1)} %\n'
            '左右を直したコマ ${q.swappedFrames} / ${q.frames}・'
            '除いた点 ${q.removedPoints}\n'
            '動画 ${v.width}×${v.height}・毎秒 ${v.fps.toStringAsFixed(0)} コマ\n'
            '推定器 ${result.report.series.estimator}',
            style: const TextStyle(fontSize: 14, color: mutedColor),
          ),
        ],
      ),
    );
  }
}
