// DD-003-011 素振りを見つける / DD-003-012 局面を決める / DD-003-014 見つからない理由
// （FR-003-020, FR-003-024）
import 'dart:math' as math;

import '../math_util.dart';
import '../pose/pose_series.dart';
import 'body_signal.dart';
import 'swing.dart';

/// 素振りが見つからなかった理由と、撮り直し方。
enum NoSwingReason {
  noPerson('人を見つけられませんでした', '全身が画面に入る位置で、明るくして撮り直してください。'),
  noHands('手の動きを追えませんでした', '部屋を明るくし、背景と違う色の服で撮り直してください。'),
  noRaise('手が上がる動きが見つかりませんでした', '構えてからトップまで振り上げてください。撮影の秒数が足りないときは設定で延ばせます。'),
  noFollow('振り抜く動きが見つかりませんでした', 'トップから止めずに、フィニッシュまで振り抜いてください。');

  const NoSwingReason(this.message, this.remedy);
  final String message;
  final String remedy;
}

class Detection {
  const Detection(this.swings, [this.reason]);
  final List<Swing> swings;
  final NoSwingReason? reason;
}

const _enterHigh = 0.22;
const _exitHigh = 0.12;
const _maxLowSeconds = 1.0;
const _maxGapSeconds = 0.5;
const _topBand = 0.03;
const _downSeconds = (0.15, 1.2);

/// 構えからインパクトまでに腰がこれより動いたら、歩いているとみなす（鼻〜足首を 1）。
const _maxHipTravel = 0.25;

class _High {
  _High(this.first, this.last);
  int first;
  int last;
}

Detection detectSwings(PoseSeries s, CameraView view) {
  final found = s.frames.where((f) => f.joints.length >= 6).length;
  if (found < 10) return const Detection([], NoSwingReason.noPerson);
  final h = handSignal(s);
  if (h.length < 10) return const Detection([], NoSwingReason.noHands);

  final heights = [for (final v in h) v.height];
  heights.sort();
  final base = median(heights.sublist(0, math.max(1, heights.length ~/ 4)));

  // 高い区間を 2 つのしきい値で切り出す
  final highs = <_High>[];
  _High? now;
  for (var i = 0; i < h.length; i++) {
    final up = h[i].height - base;
    final broken = i > 0 && h[i].t - h[i - 1].t > _maxGapSeconds;
    if (broken) now = null;
    if (now == null) {
      if (up >= _enterHigh) {
        now = _High(i, i);
        highs.add(now);
      }
    } else if (up < _exitHigh) {
      now = null;
    } else {
      now.last = i;
    }
  }
  if (highs.isEmpty) return const Detection([], NoSwingReason.noRaise);

  final speed = handSpeed(h);
  final swings = <Swing>[];
  var k = 0;
  while (k + 1 < highs.length) {
    final back = highs[k];
    final follow = highs[k + 1];
    final low = h[follow.first].t - h[back.last].t;
    var gap = false;
    for (var i = back.last + 1; i <= follow.first; i++) {
      if (h[i].t - h[i - 1].t > _maxGapSeconds) gap = true;
    }
    if (!gap && low <= _maxLowSeconds) {
      final swing = _phases(s, h, speed, base, back, follow, view);
      if (_plausible(s, h, swing, back)) {
        swings.add(swing);
        k += 2; // フォローの区間を次のバックスイングに使わない
        continue;
      }
    }
    k++;
  }
  return swings.isEmpty
      ? const Detection([], NoSwingReason.noFollow)
      : Detection(swings);
}

/// 歩く・構え直す動きを除く。
bool _plausible(PoseSeries s, List<HandSample> h, Swing swing, _High back) {
  final top = swing[Phase.top]!;
  final impact = swing[Phase.impact]!;
  final down = impact - top;
  if (down < _downSeconds.$1 || down > _downSeconds.$2) return false;
  final from = swing[Phase.address] ?? h[back.first].t;
  double? lo;
  double? hi;
  for (var i = s.indexAt(from); i < s.frames.length; i++) {
    final f = s.frames[i];
    if (f.t > impact) break;
    final hip = f.mid(Joint.leftHip, Joint.rightHip);
    if (hip == null) continue;
    lo = lo == null ? hip.x : math.min(lo, hip.x);
    hi = hi == null ? hip.x : math.max(hi, hip.x);
  }
  if (lo == null || hi == null) return false;
  return (hi - lo) / h[back.first].body <= _maxHipTravel;
}

Swing _phases(
  PoseSeries s,
  List<HandSample> h,
  List<double> speed,
  double base,
  _High back,
  _High follow,
  CameraView view,
) {
  final out = <Phase, double>{};

  // トップ: 最高点から 0.03 以内にいる最後の時刻
  var peak = back.first;
  for (var i = back.first; i <= back.last; i++) {
    if (h[i].height > h[peak].height) peak = i;
  }
  var top = peak;
  for (var i = peak; i <= back.last; i++) {
    if (h[i].height >= h[peak].height - _topBand) top = i;
  }
  var holdFrom = peak;
  while (holdFrom > back.first &&
      h[holdFrom - 1].height >= h[peak].height - _topBand) {
    holdFrom--;
  }
  out[Phase.top] = h[top].t;

  // アドレス: 高くなり始めから遡り、手が止まっている最後の時刻
  int? address;
  for (var i = back.first; i > 0; i--) {
    if (h[back.first].t - h[i].t > 2.0) break;
    if (h[i].t - h[i - 1].t > _maxGapSeconds) break;
    if (speed[i] >= 0.10 || h[i].height - base > _exitHigh) continue;
    var still = true;
    for (var m = i; m >= 0 && h[i].t - h[m].t <= 0.1; m--) {
      if (speed[m] >= 0.10) still = false;
    }
    if (still) {
      address = i;
      break;
    }
  }
  if (address != null) out[Phase.address] = h[address].t;

  // インパクト: いちばん低い時刻。正面では横の位置が構えに戻る時刻
  var impact = back.last + 1;
  for (var i = back.last + 1; i < follow.first; i++) {
    if (h[i].height < h[impact].height) impact = i;
  }
  var impactT = h[impact].t;
  if (view == CameraView.front && address != null) {
    final x0 = h[address].pos.x;
    double? best;
    for (var i = back.last + 1; i <= follow.first; i++) {
      final a = h[i - 1];
      final b = h[i];
      final da = a.pos.x - x0;
      final db = b.pos.x - x0;
      if (da * db > 0 || da == db) continue;
      final t = a.t + (b.t - a.t) * da / (da - db);
      if ((t - h[impact].t).abs() > 0.12) continue;
      if (best == null ||
          (t - h[impact].t).abs() < (best - h[impact].t).abs()) {
        best = t;
      }
    }
    if (best != null) impactT = best;
  }
  out[Phase.impact] = impactT;

  // フィニッシュ: 体（肩と腰の中点）が落ち着いた最初の時刻。無ければフォローの最高点。
  // 手と顔は、体が回った姿勢では隠れて推定が揺れるため使わない
  final finish = _settled(
    s,
    impactT + 0.3,
    impactT + 1.5,
    h[follow.first].body,
  );
  if (finish != null) {
    out[Phase.finish] = finish;
  } else {
    var peakF = follow.first;
    for (var i = follow.first; i <= follow.last; i++) {
      if (h[i].height > h[peakF].height) peakF = i;
    }
    if (h[peakF].t > impactT) out[Phase.finish] = h[peakF].t;
  }

  return Swing(out, const {}, h[top].t - h[holdFrom].t);
}

/// 体の速さが毎秒 0.20 体を下回って 0.1 秒続く最初の時刻。
double? _settled(PoseSeries s, double from, double to, double body) {
  double? since;
  for (var i = s.indexAt(from); i < s.frames.length; i++) {
    final t = s.frames[i].t;
    if (t < from) continue;
    if (t > to) break;
    final v = _bodySpeed(s, i, body);
    if (v == null || v >= 0.20) {
      since = null;
    } else {
      since ??= t;
      if (t - since >= 0.1) return since;
    }
  }
  return null;
}

double? _bodySpeed(PoseSeries s, int i, double body) {
  final a = s.frames[s.indexAt(s.frames[i].t - 0.05)];
  final b = s.frames[s.indexAt(s.frames[i].t + 0.05)];
  if (b.t <= a.t) return null;
  double? worst;
  for (final (l, r) in const [
    (Joint.leftShoulder, Joint.rightShoulder),
    (Joint.leftHip, Joint.rightHip),
  ]) {
    final p = a.mid(l, r);
    final q = b.mid(l, r);
    if (p == null || q == null) return null;
    final v = p.distanceTo(q) / (b.t - a.t) / body;
    if (worst == null || v > worst) worst = v;
  }
  return worst;
}
