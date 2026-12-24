// DD-003-010 手の高さと体の大きさ（FR-003-020）
import '../math_util.dart';
import '../pose/pose_series.dart';

/// 1 コマ分の手の動き。
class HandSample {
  const HandSample(this.index, this.t, this.height, this.pos, this.body);

  /// 元のコマの番号。
  final int index;
  final double t;

  /// 手の高さ。肩が 0、上が正（鼻から足首までを 1 とする）。
  final double height;

  /// 手の位置（画面の座標）。
  final Pt pos;

  /// 鼻から足首までの縦の長さ（画面の座標）。
  final double body;
}

Pt? _meanOf(PoseFrame f, Joint a, Joint b) {
  final p = f[a];
  final q = f[b];
  if (p != null && q != null) return Pt.mid(p, q);
  return p ?? q;
}

Pt? handOf(PoseFrame f) => _meanOf(f, Joint.leftWrist, Joint.rightWrist);

/// 頭の点。両耳の中点、無ければ鼻。
Pt? headOf(PoseFrame f) =>
    f.mid(Joint.leftEar, Joint.rightEar) ?? f[Joint.nose];

List<HandSample> handSignal(PoseSeries s) {
  final n = s.frames.length;
  final span = List<double?>.filled(n, null);
  for (var i = 0; i < n; i++) {
    final nose = s.frames[i][Joint.nose];
    final ankle = _meanOf(s.frames[i], Joint.leftAnkle, Joint.rightAnkle);
    if (nose != null && ankle != null && ankle.y - nose.y > 0.05) {
      span[i] = ankle.y - nose.y;
    }
  }
  // 前後 0.5 秒の中央値。計算量を抑えるため 0.1 秒ごとに求めて使い回す
  final cache = <int, double?>{};
  double? scaleAt(int i) {
    final key = (s.frames[i].t * 10).round();
    return cache.putIfAbsent(key, () {
      final v = <double>[];
      for (var k = s.indexAt(key / 10 - 0.5); k < n; k++) {
        if (s.frames[k].t > key / 10 + 0.5) break;
        if (span[k] != null) v.add(span[k]!);
      }
      return v.isEmpty ? null : median(v);
    });
  }

  final out = <HandSample>[];
  for (var i = 0; i < n; i++) {
    final f = s.frames[i];
    final hand = handOf(f);
    final shoulder = _meanOf(f, Joint.leftShoulder, Joint.rightShoulder);
    final scale = scaleAt(i);
    if (hand == null || shoulder == null || scale == null) continue;
    out.add(HandSample(i, f.t, (shoulder.y - hand.y) / scale, hand, scale));
  }
  return out;
}

/// 手の速さ（体の長さ / 秒）。前後 0.05 秒の差から求める。
List<double> handSpeed(List<HandSample> h) {
  final out = List<double>.filled(h.length, 0);
  var lo = 0;
  var hi = 0;
  for (var i = 0; i < h.length; i++) {
    while (h[i].t - h[lo].t > 0.05) {
      lo++;
    }
    while (hi + 1 < h.length && h[hi + 1].t - h[i].t <= 0.05) {
      hi++;
    }
    final dt = h[hi].t - h[lo].t;
    out[i] = dt <= 0
        ? double.infinity
        : h[hi].pos.distanceTo(h[lo].pos) / dt / h[i].body;
  }
  return out;
}
