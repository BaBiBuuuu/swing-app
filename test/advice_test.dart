// DD-003-016, DD-003-017, DD-003-019（FR-003-023, FR-003-025, FR-003-042）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/advice/advice.dart';
import 'package:swing_app/core/advice/metrics.dart';

List<Metric> _swing(Map<MetricKind, Metric> m) => [
  for (final k in MetricKind.values) m[k] ?? Metric.unknown(k, '理由'),
];

Metric _good(MetricKind k, double v) => Metric.measured(k, v, '$v');
Metric _bad(MetricKind k, double v, Fault f, double sev) =>
    Metric.measured(k, v, '$v', fault: f, severity: sev);

void main() {
  test('すべての外れ方に、状況・理由・練習がある。すべての指標に良いときの文がある', () {
    for (final f in Fault.values) {
      final t = adviceTexts[f]!;
      expect([t.what, t.why, t.drill].every((s) => s.length > 8), isTrue);
    }
    expect(praiseTexts.keys.toSet(), MetricKind.values.toSet());
  });

  test('半数以上で外れたものだけを「直す」とし、外れの大きいものを最優先にする', () {
    final all = summarize([
      _swing({
        MetricKind.head: _bad(MetricKind.head, 9, Fault.headUp, 0.8),
        MetricKind.tempo: _bad(
          MetricKind.tempo,
          1.9,
          Fault.tempoFastBack,
          0.05,
        ),
        MetricKind.size: _bad(MetricKind.size, -9, Fault.small, 1),
      }),
      _swing({
        MetricKind.head: _bad(MetricKind.head, 8, Fault.headUp, 0.6),
        MetricKind.tempo: _bad(
          MetricKind.tempo,
          1.9,
          Fault.tempoFastBack,
          0.05,
        ),
        MetricKind.size: _good(MetricKind.size, 3),
      }),
      _swing({
        MetricKind.head: _good(MetricKind.head, 2),
        MetricKind.size: _good(MetricKind.size, 3),
      }),
    ]);
    MetricSummary of(MetricKind k) => all.firstWhere((m) => m.kind == k);
    expect(of(MetricKind.size).verdict, Verdict.good); // 3 回中 1 回
    expect(of(MetricKind.tempo).measuredCount, 2);
    expect(of(MetricKind.spine).verdict, Verdict.unknown);
    expect(topIssue(all)!.kind, MetricKind.head);
    expect(topIssue(all)!.fixCount, 2);
    expect(topIssue(summarize([_swing({})])), isNull);
    expect(summarize([]).every((m) => m.verdict == Verdict.unknown), isTrue);
  });

  test('前回との差は、目安への近さで良し悪しを言う', () {
    MetricSummary now(MetricKind k, double v) => summarize([
      _swing({k: _good(k, v)}),
    ]).firstWhere((m) => m.kind == k);
    expect(compareWith(now(MetricKind.head, 6), 9)!.trend, Trend.better);
    expect(compareWith(now(MetricKind.head, 9), 6)!.trend, Trend.worse);
    expect(compareWith(now(MetricKind.tempo, 3.5), 2.5)!.trend, Trend.same);
    expect(compareWith(now(MetricKind.tempo, 3), null), isNull);
  });
}
