// DD-003-003 飛びはねを除き、短い途切れを補い、なめらかにする（FR-003-013）
import '../math_util.dart';
import 'pose_series.dart';
import 'swap_fixer.dart';

class CleanResult {
  const CleanResult(this.series, this.swappedFrames, this.removed);

  final PoseSeries series;
  final Set<int> swappedFrames;

  /// 除いた点の数（コマの番号ごと）。
  final Map<int, int> removed;
}

const _outlierWindow = 0.06; // 秒
const _outlierMin = 0.04; // 体
const _outlierMad = 4.0;
const _maxFill = 0.10; // 秒
const _smoothWindow = 0.04; // 秒

/// 画面上の体の長さ。測れなければ 1（画面の高さ）。
double roughBodyLength(List<PoseFrame> frames) {
  final v = <double>[];
  for (final f in frames) {
    final nose = f[Joint.nose];
    final ankle = f[Joint.leftAnkle] ?? f[Joint.rightAnkle];
    if (nose != null && ankle != null && ankle.y - nose.y > 0.05) {
      v.add(ankle.y - nose.y);
    }
  }
  return v.isEmpty ? 1 : median(v) / 0.87;
}

CleanResult cleanPose(PoseSeries raw) {
  final body = roughBodyLength(raw.frames);
  final fixed = fixSwaps(raw.frames, body);
  final maps = [for (final f in fixed.frames) Map.of(f.joints)];
  final t = [for (final f in raw.frames) f.t];
  final removed = <int, int>{};

  for (final j in Joint.values) {
    // 1. 飛びはね
    final idx = [
      for (var i = 0; i < maps.length; i++)
        if (maps[i][j] != null) i,
    ];
    final drop = <int>[];
    var lo = 0;
    var hi = 0;
    for (var k = 0; k < idx.length; k++) {
      while (t[idx[k]] - t[idx[lo]] > _outlierWindow) {
        lo++;
      }
      while (hi < idx.length && t[idx[hi]] - t[idx[k]] <= _outlierWindow) {
        hi++;
      }
      if (hi - lo < 4) continue;
      final xs = <double>[];
      final ys = <double>[];
      for (var m = lo; m < hi; m++) {
        xs.add(maps[idx[m]][j]!.pos.x);
        ys.add(maps[idx[m]][j]!.pos.y);
      }
      final c = Pt(median(xs), median(ys));
      final d = [
        for (var m = 0; m < xs.length; m++) Pt(xs[m], ys[m]).distanceTo(c),
      ];
      final off = maps[idx[k]][j]!.pos.distanceTo(c);
      if (off > _outlierMin * body && off > _outlierMad * median(d)) {
        drop.add(idx[k]);
      }
    }
    for (final i in drop) {
      maps[i].remove(j);
      removed[i] = (removed[i] ?? 0) + 1;
    }

    // 2. 短い途切れ
    var prev = -1;
    for (var i = 0; i < maps.length; i++) {
      final p = maps[i][j];
      if (p == null) continue;
      if (prev >= 0 && i - prev > 1 && t[i] - t[prev] <= _maxFill) {
        final a = maps[prev][j]!;
        for (var m = prev + 1; m < i; m++) {
          final k = (t[m] - t[prev]) / (t[i] - t[prev]);
          maps[m][j] = JointPoint(
            a.pos + (p.pos - a.pos) * k,
            a.confidence < p.confidence ? a.confidence : p.confidence,
            PointOrigin.filled,
          );
        }
      }
      prev = i;
    }

    // 3. なめらかさ（続いている区間ごと）
    var s = 0;
    while (s < maps.length) {
      if (maps[s][j] == null) {
        s++;
        continue;
      }
      var e = s;
      while (e + 1 < maps.length && maps[e + 1][j] != null) {
        e++;
      }
      _smoothRun(maps, t, j, s, e);
      s = e + 1;
    }
  }

  return CleanResult(
    raw.withFrames([
      for (var i = 0; i < maps.length; i++)
        PoseFrame(t[i], maps[i], raw.frames[i].joints3),
    ]),
    fixed.swappedFrames,
    removed,
  );
}

/// 前後の点に 2 次式を当てはめ、中央の値を取る。
void _smoothRun(
  List<Map<Joint, JointPoint>> maps,
  List<double> t,
  Joint j,
  int s,
  int e,
) {
  if (e - s < 4) return;
  final src = [for (var i = s; i <= e; i++) maps[i][j]!.pos];
  var lo = s;
  var hi = s;
  for (var i = s; i <= e; i++) {
    while (t[i] - t[lo] > _smoothWindow + 1e-6) {
      lo++;
    }
    while (hi < e && t[hi + 1] - t[i] <= _smoothWindow + 1e-6) {
      hi++;
    }
    if (hi - lo < 3) continue;
    double s0 = 0, s1 = 0, s2 = 0, s3 = 0, s4 = 0;
    double x0 = 0, x1 = 0, x2 = 0, y0 = 0, y1 = 0, y2 = 0;
    for (var m = lo; m <= hi; m++) {
      final u = (t[m] - t[i]) / _smoothWindow;
      final u2 = u * u;
      final p = src[m - s];
      s0 += 1;
      s1 += u;
      s2 += u2;
      s3 += u2 * u;
      s4 += u2 * u2;
      x0 += p.x;
      x1 += p.x * u;
      x2 += p.x * u2;
      y0 += p.y;
      y1 += p.y * u;
      y2 += p.y * u2;
    }
    final det =
        s0 * (s2 * s4 - s3 * s3) -
        s1 * (s1 * s4 - s2 * s3) +
        s2 * (s1 * s3 - s2 * s2);
    if (det.abs() < 1e-9) continue;
    double solve(double a, double b, double c) =>
        (a * (s2 * s4 - s3 * s3) -
            s1 * (b * s4 - c * s3) +
            s2 * (b * s3 - c * s2)) /
        det;
    maps[i][j] = maps[i][j]!.copyWith(
      pos: Pt(solve(x0, x1, x2), solve(y0, y1, y2)),
    );
  }
}
