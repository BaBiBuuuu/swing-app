// DD-003-015 指標（FR-003-022, FR-003-024）
import 'dart:math' as math;

import '../math_util.dart';
import '../pose/pose_series.dart';
import '../swing/body_signal.dart';
import '../swing/swing.dart';

enum MetricKind {
  tempo('テンポ', '2.0〜4.5 : 1', ''),
  spine('前傾の維持', '変化 5 度以内', '度'),
  head('頭の動き', '身長の 5 % 以内', '%'),
  sway('腰の横移動', '身長の 5 % 以内', '%'),
  size('スイングの大きさ', '手が肩の高さ以上', ''),
  finish('フィニッシュ', '1 秒以上静止', '秒');

  const MetricKind(this.label, this.target, this.unit);
  final String label;
  final String target;
  final String unit;
}

/// 外れ方の向き。指摘の文を選ぶのに使う。
enum Fault {
  tempoFastBack,
  tempoSlowDown,
  spineUp,
  spineDown,
  headSide,
  headUp,
  headDown,
  sway,
  small,
  noHold,
}

enum Verdict { good, fix, unknown }

class Metric {
  const Metric.measured(
    this.kind,
    this.value,
    this.display, {
    this.fault,
    this.severity = 0,
    this.note = '',
  }) : reason = '';

  const Metric.unknown(this.kind, this.reason)
    : value = null,
      display = '測れませんでした',
      fault = null,
      severity = 0,
      note = '';

  final MetricKind kind;
  final double? value;
  final String display;
  final Fault? fault;

  /// 目安からの外れ方。目安ちょうどで 0、目安の 2 倍外れて 1。
  final double severity;

  /// 測れなかった理由。
  final String reason;

  /// 値の読み方の注意。
  final String note;

  Verdict get verdict => value == null
      ? Verdict.unknown
      : fault == null
      ? Verdict.good
      : Verdict.fix;
}

const tempoRange = (2.0, 4.5);
const spineLimit = 5.0;
const headLimit = 5.0;
const swayLimit = 5.0;
const holdLimit = 1.0;

/// 手の高さの測定の幅（身長の %）。これより低いときだけ「直す」とする。
const sizeMargin = 2.0;
const _holdRadius = 0.08;
const _handDrop = 0.15;
const _holdPatience = 0.3;
const _around = 0.02;

/// 素振りの間の体の長さ（画面の座標）。鼻〜足首の 90 % 点 ÷ 0.87。
double? swingBodyLength(PoseSeries s, Swing w) {
  final v = <double>[];
  for (var i = s.indexAt(w.start); i >= 0 && i < s.frames.length; i++) {
    final f = s.frames[i];
    if (f.t > w.end + 0.5) break;
    final nose = f[Joint.nose];
    final ankle = f.mid(Joint.leftAnkle, Joint.rightAnkle);
    if (nose != null && ankle != null && ankle.y > nose.y) {
      v.add(ankle.y - nose.y);
    }
  }
  return v.length < 5 ? null : quantile(v, 0.9) / 0.87;
}

/// 時刻の前後 0.02 秒の中央値。補間した点・推定できていない点は使わない。
Pt? _at(PoseSeries s, double t, List<Joint> joints) {
  final xs = <double>[];
  final ys = <double>[];
  final near = s.indexAt(t);
  if (near < 0) return null;
  for (var i = near; i >= 0 && t - s.frames[i].t <= _around; i--) {
    _collect(s.frames[i], joints, xs, ys);
  }
  for (
    var i = near + 1;
    i < s.frames.length && s.frames[i].t - t <= _around;
    i++
  ) {
    _collect(s.frames[i], joints, xs, ys);
  }
  return xs.isEmpty ? null : Pt(median(xs), median(ys));
}

void _collect(
  PoseFrame f,
  List<Joint> joints,
  List<double> xs,
  List<double> ys,
) {
  var x = 0.0;
  var y = 0.0;
  for (final j in joints) {
    final p = f.joints[j];
    if (p == null || p.origin == PointOrigin.filled) return;
    x += p.pos.x;
    y += p.pos.y;
  }
  xs.add(x / joints.length);
  ys.add(y / joints.length);
}

/// 頭の点を 2 つの時刻で比べる。同じ関節どうしで比べる（耳と鼻を混ぜない）。
(Pt, Pt)? _headPair(PoseSeries s, double a, double b) {
  for (final joints in const [
    [Joint.leftEar, Joint.rightEar],
    [Joint.nose],
  ]) {
    final p = _at(s, a, joints);
    final q = _at(s, b, joints);
    if (p != null && q != null) return (p, q);
  }
  return null;
}

const _hips = [Joint.leftHip, Joint.rightHip];
const _shoulders = [Joint.leftShoulder, Joint.rightShoulder];

/// [heightCm] を渡すと、動きの量を cm でも示す。
List<Metric> measureSwing(
  PoseSeries s,
  Swing w,
  CameraView view, {
  double? heightCm,
}) => [
  _tempo(w),
  _spine(s, w, view),
  _head(s, w, view, heightCm),
  _sway(s, w, view, heightCm),
  _size(s, w, heightCm),
  _finish(s, w),
];

String _missing(List<Phase> p, Swing w) =>
    '${p.where((e) => w[e] == null).map((e) => e.label).join('・')}を見つけられませんでした。'
    '動画の画面で指定できます。';

Metric _tempo(Swing w) {
  const need = [Phase.address, Phase.top, Phase.impact];
  if (need.any((p) => w[p] == null)) {
    return Metric.unknown(MetricKind.tempo, _missing(need, w));
  }
  final back = w[Phase.top]! - w[Phase.address]!;
  final down = w[Phase.impact]! - w[Phase.top]!;
  if (back <= 0 || down <= 0) {
    return const Metric.unknown(MetricKind.tempo, '局面の順番が合いません。動画の画面で直してください。');
  }
  final r = back / down;
  return Metric.measured(
    MetricKind.tempo,
    r,
    '${r.toStringAsFixed(1)} : 1（上げ ${back.toStringAsFixed(2)} 秒・下ろし ${down.toStringAsFixed(2)} 秒）',
    fault: r < tempoRange.$1
        ? Fault.tempoFastBack
        : r > tempoRange.$2
        ? Fault.tempoSlowDown
        : null,
    severity: r < tempoRange.$1
        ? tempoRange.$1 / r - 1
        : math.max(0, r / tempoRange.$2 - 1),
    note: w.topHoldSeconds >= 0.4 && !w.isManual(Phase.top)
        ? 'トップで約 ${w.topHoldSeconds.toStringAsFixed(1)} 秒止めているため、比は大きめに出ます。'
        : '',
  );
}

Metric _spine(PoseSeries s, Swing w, CameraView view) {
  const kind = MetricKind.spine;
  if (view != CameraView.behind) {
    return const Metric.unknown(kind, '前傾は「後方」から撮ると測れます。');
  }
  const need = [Phase.address, Phase.impact];
  if (need.any((p) => w[p] == null)) {
    return Metric.unknown(kind, _missing(need, w));
  }
  double? angle(double t) {
    final h = _at(s, t, _hips);
    final c = _at(s, t, _shoulders);
    if (h == null || c == null) return null;
    return toDegrees(math.atan2((c.x - h.x).abs(), h.y - c.y));
  }

  final a = angle(w[Phase.address]!);
  final b = angle(w[Phase.impact]!);
  if (a == null || b == null) {
    return const Metric.unknown(kind, '肩か腰が映っていないコマがあります。');
  }
  final d = b - a;
  return Metric.measured(
    kind,
    d.abs(),
    '${d.abs().toStringAsFixed(1)} 度${d.abs() < 0.5
        ? ''
        : d < 0
        ? ' 起き上がり'
        : ' 深くなる'}'
    '（構え ${a.toStringAsFixed(0)} 度 → インパクト ${b.toStringAsFixed(0)} 度）',
    fault: d.abs() <= spineLimit
        ? null
        : d < 0
        ? Fault.spineUp
        : Fault.spineDown,
    severity: math.max(0, d.abs() / spineLimit - 1),
  );
}

String _cm(double percent, double? heightCm) => heightCm == null
    ? ''
    : '（約 ${(percent.abs() / 100 * heightCm).toStringAsFixed(0)} cm）';

Metric _head(PoseSeries s, Swing w, CameraView view, double? heightCm) {
  const kind = MetricKind.head;
  const need = [Phase.address, Phase.impact];
  if (need.any((p) => w[p] == null)) {
    return Metric.unknown(kind, _missing(need, w));
  }
  final body = swingBodyLength(s, w);
  final pair = _headPair(s, w[Phase.address]!, w[Phase.impact]!);
  if (body == null || pair == null) {
    return const Metric.unknown(kind, '頭か足首が映っていないコマがあります。');
  }
  final (a, b) = pair;
  final side = (b.x - a.x).abs() / body * 100;
  final vertical = (b.y - a.y) / body * 100; // 正 = 下がった
  final front = view == CameraView.front;
  final worst = front ? math.max(side, vertical.abs()) : vertical.abs();
  final upDown =
      '上下 ${vertical.abs().toStringAsFixed(1)} %${vertical.abs() < 0.5
          ? ''
          : vertical > 0
          ? ' 沈む'
          : ' 浮く'}';
  return Metric.measured(
    kind,
    worst,
    front
        ? '左右 ${side.toStringAsFixed(1)} %${_cm(side, heightCm)}・$upDown${_cm(vertical, heightCm)}'
        : '$upDown${_cm(vertical, heightCm)}',
    fault: worst <= headLimit
        ? null
        : front && side >= vertical.abs()
        ? Fault.headSide
        : vertical > 0
        ? Fault.headDown
        : Fault.headUp,
    severity: math.max(0, worst / headLimit - 1),
    note: front ? '' : '左右の動きは「正面」から撮ると測れます。',
  );
}

Metric _sway(PoseSeries s, Swing w, CameraView view, double? heightCm) {
  const kind = MetricKind.sway;
  if (view != CameraView.front) {
    return const Metric.unknown(kind, '腰の横移動は「正面」から撮ると測れます。');
  }
  const need = [Phase.address, Phase.top];
  if (need.any((p) => w[p] == null)) {
    return Metric.unknown(kind, _missing(need, w));
  }
  final body = swingBodyLength(s, w);
  final a = _at(s, w[Phase.address]!, _hips);
  final b = _at(s, w[Phase.top]!, _hips);
  final ia = s.indexAt(w[Phase.address]!);
  final ib = s.indexAt(w[Phase.top]!);
  final ha = ia < 0 ? null : handOf(s.frames[ia]);
  final hb = ib < 0 ? null : handOf(s.frames[ib]);
  if (body == null || a == null || b == null || ha == null || hb == null) {
    return const Metric.unknown(kind, '腰か手が映っていないコマがあります。');
  }
  // トップで手がある側 = 飛球線の後ろ側
  final side = hb.x >= ha.x ? 1.0 : -1.0;
  final v = (b.x - a.x) * side / body * 100;
  return Metric.measured(
    kind,
    v,
    v.abs() < 0.5
        ? 'ほぼ動いていない'
        : '${v > 0 ? '後ろ' : '目標側'}へ ${v.abs().toStringAsFixed(1)} %${_cm(v, heightCm)}',
    fault: v > swayLimit ? Fault.sway : null,
    severity: math.max(0, v / swayLimit - 1),
  );
}

Metric _size(PoseSeries s, Swing w, double? heightCm) {
  const kind = MetricKind.size;
  if (w[Phase.top] == null) {
    return Metric.unknown(kind, _missing(const [Phase.top], w));
  }
  final t = w[Phase.top]!;
  final body = swingBodyLength(s, w);
  final shoulder = _at(s, t, _shoulders);
  final hand =
      _at(s, t, const [Joint.leftWrist, Joint.rightWrist]) ??
      _at(s, t, const [Joint.leftWrist]) ??
      _at(s, t, const [Joint.rightWrist]);
  if (body == null || shoulder == null || hand == null) {
    return const Metric.unknown(kind, 'トップで手か肩が映っていません。');
  }
  final v = (shoulder.y - hand.y) / body * 100;
  return Metric.measured(
    kind,
    v,
    v.abs() < 0.5
        ? '手は肩と同じ高さ'
        : '手は肩より ${v.abs().toStringAsFixed(1)} %${_cm(v, heightCm)}${v > 0 ? '上' : '下'}',
    fault: v < -sizeMargin ? Fault.small : null,
    severity: math.max(0, (-v - sizeMargin) / 5),
  );
}

Metric _finish(PoseSeries s, Swing w) {
  const kind = MetricKind.finish;
  if (w[Phase.finish] == null) {
    return Metric.unknown(kind, _missing(const [Phase.finish], w));
  }
  final from = w[Phase.finish]!;
  final body = swingBodyLength(s, w);
  final i0 = s.indexAt(from);
  if (body == null || i0 < 0) {
    return const Metric.unknown(kind, '頭か足首が映っていないコマがあります。');
  }
  final origin = [_at(s, from, _shoulders), _at(s, from, _hips)];
  if (origin.any((p) => p == null)) {
    return const Metric.unknown(kind, 'フィニッシュで肩か腰が映っていません。');
  }
  double? handHeight(PoseFrame f) {
    final hand = handOf(f);
    final c = f.mid(Joint.leftShoulder, Joint.rightShoulder);
    return hand == null || c == null ? null : (c.y - hand.y) / body;
  }

  // 落ち着いた直後 0.3 秒の手の高さを基準にする
  final first = <double>[
    for (var i = i0; i < s.frames.length && s.frames[i].t <= from + 0.3; i++)
      ?handHeight(s.frames[i]),
  ];
  final level = first.isEmpty ? null : median(first);

  // 一瞬の推定の揺れは見逃し、0.3 秒続けて離れたら、離れ始めた時刻までを静止とする
  double? leftAt;
  var end = from;
  var moved = false;
  for (var i = i0; i < s.frames.length; i++) {
    final f = s.frames[i];
    final a = f.mid(Joint.leftShoulder, Joint.rightShoulder);
    final b = f.mid(Joint.leftHip, Joint.rightHip);
    if (a == null || b == null) {
      if (f.t - end > _holdPatience) break;
      continue;
    }
    final hand = handHeight(f);
    final away =
        a.distanceTo(origin[0]!) > _holdRadius * body ||
        b.distanceTo(origin[1]!) > _holdRadius * body ||
        (level != null && hand != null && level - hand > _handDrop);
    if (!away) {
      leftAt = null;
      end = f.t;
    } else {
      leftAt ??= f.t;
      if (f.t - leftAt >= _holdPatience) {
        moved = true;
        break;
      }
    }
  }
  final held = end - from;
  if (!moved && held < holdLimit) {
    return const Metric.unknown(
      kind,
      'フィニッシュの途中で動画が終わったか、体が映らなくなりました。撮影の秒数を延ばしてください。',
    );
  }
  return Metric.measured(
    kind,
    held,
    '${held.toStringAsFixed(1)} 秒静止',
    fault: held < holdLimit ? Fault.noHold : null,
    severity: math.max(0, (holdLimit - held) / holdLimit),
  );
}
