// DD-003-018 回旋の参考値（FR-003-014, FR-003-026）
import 'dart:math' as math;

import '../math_util.dart';
import '../pose/pose_series.dart';
import '../swing/swing.dart';

/// アドレスからトップまでの回旋の目安（度）。単眼の奥行き推定によるため、良否の判定には使わない。
class RotationReference {
  const RotationReference(this.pelvis, this.chest);
  final double pelvis;
  final double chest;
}

RotationReference? rotationReference(PoseSeries s, Swing w) {
  final a = w[Phase.address];
  final b = w[Phase.top];
  if (a == null || b == null) return null;
  final p = _turn(s, a, b, Joint.leftHip, Joint.rightHip);
  final c = _turn(s, a, b, Joint.leftShoulder, Joint.rightShoulder);
  return p == null || c == null ? null : RotationReference(p, c);
}

double? _turn(PoseSeries s, double a, double b, Joint l, Joint r) {
  final p = _heading(s, a, l, r);
  final q = _heading(s, b, l, r);
  return p == null || q == null ? null : wrapDegrees(q - p).abs();
}

/// 右→左の線を水平面に落とした向き。前後 0.05 秒の平均（向きの平均なのでベクトルで足す）。
double? _heading(PoseSeries s, double t, Joint l, Joint r) {
  var x = 0.0;
  var z = 0.0;
  var n = 0;
  for (final f in s.frames) {
    if (f.t < t - 0.05) continue;
    if (f.t > t + 0.05) break;
    final p = f.joints3[l];
    final q = f.joints3[r];
    if (p == null || q == null) continue;
    x += p.x - q.x;
    z += p.z - q.z;
    n++;
  }
  if (n == 0 || (x.abs() < 1e-6 && z.abs() < 1e-6)) return null;
  return toDegrees(math.atan2(z, x));
}
