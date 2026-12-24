// DD-003-003, DD-003-010, DD-003-015 で共に使う小さな計算
import 'dart:math' as math;

double median(List<double> v) {
  final s = [...v]..sort();
  final n = s.length;
  return n.isOdd ? s[n ~/ 2] : (s[n ~/ 2 - 1] + s[n ~/ 2]) / 2;
}

/// 0〜1 の位置の値（並べ替えて近いもの）。
double quantile(List<double> v, double q) {
  final s = [...v]..sort();
  return s[((s.length - 1) * q).round()];
}

/// 角度の差を -180〜180 度に畳む。
double wrapDegrees(double d) {
  var r = d % 360;
  if (r > 180) r -= 360;
  if (r <= -180) r += 360;
  return r;
}

double toDegrees(double rad) => rad * 180 / math.pi;
