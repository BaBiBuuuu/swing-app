// DD-003-016 指摘の文 / DD-003-017 最優先で直すところ / DD-003-019 前回との差
// （FR-003-023, FR-003-025, FR-003-042）
import '../math_util.dart';
import 'metrics.dart';

class AdviceText {
  const AdviceText(this.what, this.why, this.drill);

  /// 何が起きているか。
  final String what;

  /// なぜ困るか。
  final String why;

  /// 練習の仕方。
  final String drill;
}

const Map<Fault, AdviceText> adviceTexts = {
  Fault.tempoFastBack: AdviceText(
    '振り上げが速く、下ろしとの差がつきません',
    '切り返しで慌てやすく、腕だけの振りになりやすい動きです。',
    '「いーち、に、さん」と数え、「さん」でインパクトになるように、上げに 3 倍の時間をかけて素振りを 10 回。',
  ),
  Fault.tempoSlowDown: AdviceText(
    '下ろしに比べて、振り上げの時間が長すぎます',
    '途中で動きが途切れると、勢いがクラブに伝わりません。',
    'トップで止まらず、上げ終わる前に左足を踏み込んで切り返す素振りを 10 回。',
  ),
  Fault.spineUp: AdviceText(
    'インパクトで上体が起き上がっています',
    '起き上がるとクラブが体から離れ、トップや薄い当たりの原因になります。',
    'お尻を壁に軽く付けて構え、インパクトまでお尻が壁から離れないように、ゆっくり素振りを 10 回。',
  ),
  Fault.spineDown: AdviceText(
    'インパクトで前傾が深くなっています',
    '上体が突っ込むと、ダフリの原因になります。',
    '胸の高さを変えない意識で、腰から腰までの小さな素振りを 10 回。',
  ),
  Fault.headSide: AdviceText(
    '頭が左右に動いています',
    '振る中心が動くと、当たる場所が毎回変わります。',
    '壁に頭の横を軽く付けて構え、頭を離さずに肩だけを回す動きを 10 回。',
  ),
  Fault.headUp: AdviceText(
    'インパクトで頭が浮いています',
    '頭が浮くと、クラブの最下点も上がり、薄い当たりになります。',
    'ひざの高さを保ち、打ったあとも足元を見続ける素振りを 10 回。',
  ),
  Fault.headDown: AdviceText(
    'インパクトで頭が沈んでいます',
    '沈むとクラブの最下点が下がり、ダフリの原因になります。',
    'ひざを曲げ込まず、左足で床を押して立つ意識で、ゆっくり素振りを 10 回。',
  ),
  Fault.sway: AdviceText(
    '振り上げで腰が後ろ（右）へ流れています',
    '体重が右足の外側に逃げ、戻すのに時間がかかります。',
    '右足の外側に椅子を置き、腰が当たらないように右の股関節で回る動きを 10 回。',
  ),
  Fault.small: AdviceText(
    'トップで手が肩まで上がっていません',
    '振り幅が小さいと、クラブを速く動かす距離が足りません。',
    '左肩があごの下に来るまで胸を回し、手が肩の高さを越えたところで 1 秒止める動きを 10 回。',
  ),
  Fault.noHold: AdviceText(
    'フィニッシュで止まれていません',
    '振り切ったときに左足へ乗り切れていないサインです。',
    '振り切ったら左足 1 本で立つつもりで、3 つ数えるまで止まる素振りを 10 回。',
  ),
};

const Map<MetricKind, String> praiseTexts = {
  MetricKind.tempo: '上げと下ろしの時間の比が、目安に収まっています。',
  MetricKind.spine: '構えの前傾をインパクトまで保てています。',
  MetricKind.head: 'インパクトまで頭の位置を保てています。',
  MetricKind.sway: '腰が流れず、その場で回れています。',
  MetricKind.size: 'トップで手が肩より上まで上がっています。',
  MetricKind.finish: 'フィニッシュで止まれています。',
};

const _weights = {
  MetricKind.spine: 1.3,
  MetricKind.head: 1.3,
  MetricKind.tempo: 1.1,
  MetricKind.sway: 1.1,
};

/// 収録全体での 1 つの指標。
class MetricSummary {
  const MetricSummary({
    required this.kind,
    required this.verdict,
    required this.median,
    required this.fixCount,
    required this.measuredCount,
    required this.score,
    this.fault,
    this.reason = '',
  });

  final MetricKind kind;
  final Verdict verdict;

  /// 測れた素振りの中央値。
  final double? median;
  final int fixCount;
  final int measuredCount;
  final double score;
  final Fault? fault;
  final String reason;
}

/// [perSwing] は素振りごとの指標。並びは [MetricKind] の順。
List<MetricSummary> summarize(List<List<Metric>> perSwing) => [
  for (final kind in MetricKind.values)
    _summarizeOne(kind, [
      for (final m in perSwing) m.firstWhere((e) => e.kind == kind),
    ]),
];

MetricSummary _summarizeOne(MetricKind kind, List<Metric> all) {
  final measured = [
    for (final m in all)
      if (m.value != null) m,
  ];
  if (measured.isEmpty) {
    return MetricSummary(
      kind: kind,
      verdict: Verdict.unknown,
      median: null,
      fixCount: 0,
      measuredCount: 0,
      score: 0,
      reason: all.isEmpty ? '素振りが見つかりませんでした。' : all.first.reason,
    );
  }
  final bad = [
    for (final m in measured)
      if (m.fault != null) m,
  ];
  final isFix = bad.length * 2 >= measured.length && bad.isNotEmpty;
  var score = 0.0;
  Fault? fault;
  if (isFix) {
    final sev = median([for (final m in bad) m.severity]).clamp(0.0, 3.0);
    // 目安を少し超えただけでも 0 点にしない
    score =
        bad.length / measured.length * (0.2 + sev) * (_weights[kind] ?? 1.0);
    final counts = <Fault, int>{};
    for (final m in bad) {
      counts[m.fault!] = (counts[m.fault!] ?? 0) + 1;
    }
    fault = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }
  return MetricSummary(
    kind: kind,
    verdict: isFix ? Verdict.fix : Verdict.good,
    median: median([for (final m in measured) m.value!]),
    fixCount: bad.length,
    measuredCount: measured.length,
    score: score,
    fault: fault,
  );
}

/// 最優先で直すところ。無ければ null。
MetricSummary? topIssue(List<MetricSummary> all) {
  MetricSummary? best;
  for (final m in all) {
    if (m.verdict != Verdict.fix) continue;
    if (best == null || m.score > best.score) best = m;
  }
  return best;
}

enum Trend { better, same, worse }

class MetricChange {
  const MetricChange(this.previous, this.delta, this.trend);
  final double previous;
  final double delta;
  final Trend trend;
}

/// 目安からの遠さ。0 なら目安の中。
double _distance(MetricKind k, double v) => switch (k) {
  MetricKind.tempo =>
    v < tempoRange.$1
        ? tempoRange.$1 - v
        : v > tempoRange.$2
        ? v - tempoRange.$2
        : 0,
  MetricKind.spine => v > spineLimit ? v - spineLimit : 0,
  MetricKind.head => v > headLimit ? v - headLimit : 0,
  MetricKind.sway => v > swayLimit ? v - swayLimit : 0,
  MetricKind.size => v < -sizeMargin ? -sizeMargin - v : 0,
  MetricKind.finish => v < holdLimit ? holdLimit - v : 0,
};

/// 前回との差。目安の中どうしなら「同じ」とする。
MetricChange? compareWith(MetricSummary now, double? previous) {
  final v = now.median;
  if (v == null || previous == null) return null;
  final a = _distance(now.kind, previous);
  final b = _distance(now.kind, v);
  return MetricChange(
    previous,
    v - previous,
    (a - b).abs() < 1e-9
        ? Trend.same
        : b < a
        ? Trend.better
        : Trend.worse,
  );
}
