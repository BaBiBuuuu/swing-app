// DD-003-002 左右の取り違えを直す（FR-003-012）
import 'pose_series.dart';

class SwapResult {
  const SwapResult(this.frames, this.swappedFrames);

  final List<PoseFrame> frames;

  /// どれかの組を入れ替えたコマの番号。
  final Set<int> swappedFrames;
}

/// 入れ替えの状態にいる 1 秒あたりの費用（体の長さ）。60 コマで 1 コマ 0.0015。
const _swapCostPerSecond = 0.09;
const _maxGapSeconds = 0.3;

/// 動きの合計が最小になるように、組ごとに「そのまま／入れ替え」を選ぶ。
/// [bodyLength] は画面上の体の長さ（縮尺をそろえた単位）。
SwapResult fixSwaps(List<PoseFrame> frames, double bodyLength) {
  final maps = [for (final f in frames) Map.of(f.joints)];
  final swapped = <int>{};
  for (final (l, r) in jointPairs) {
    // 両方そろっているコマだけを並べ、長い途切れで区切る
    var run = <int>[];
    void flush() {
      if (run.length > 2) {
        for (final i in _solve(frames, run, l, r, bodyLength)) {
          final a = maps[i][l]!;
          final b = maps[i][r]!;
          maps[i][l] = b.copyWith(origin: PointOrigin.swapped);
          maps[i][r] = a.copyWith(origin: PointOrigin.swapped);
          swapped.add(i);
        }
      }
      run = [];
    }

    for (var i = 0; i < frames.length; i++) {
      if (frames[i][l] == null || frames[i][r] == null) continue;
      if (run.isNotEmpty && frames[i].t - frames[run.last].t > _maxGapSeconds) {
        flush();
      }
      run.add(i);
    }
    flush();
  }
  return SwapResult([
    for (var i = 0; i < frames.length; i++)
      PoseFrame(frames[i].t, maps[i], frames[i].joints3),
  ], swapped);
}

/// 入れ替えるべきコマの番号を返す（2 状態の動的計画法）。
List<int> _solve(
  List<PoseFrame> f,
  List<int> run,
  Joint l,
  Joint r,
  double body,
) {
  final n = run.length;
  final from = List.generate(n, (_) => [0, 0]);
  var cost = [0.0, _swapCostPerSecond / 60];
  for (var k = 1; k < n; k++) {
    final a = f[run[k - 1]];
    final b = f[run[k]];
    final same = (a[l]!.distanceTo(b[l]!) + a[r]!.distanceTo(b[r]!)) / body;
    final cross = (a[l]!.distanceTo(b[r]!) + a[r]!.distanceTo(b[l]!)) / body;
    final next = [0.0, 0.0];
    for (var s = 0; s < 2; s++) {
      final stay = cost[s] + same;
      final change = cost[1 - s] + cross;
      from[k][s] = change < stay ? 1 - s : s;
      next[s] = change < stay ? change : stay;
    }
    next[1] += _swapCostPerSecond * (b.t - a.t);
    cost = next;
  }
  var s = cost[1] < cost[0] ? 1 : 0;
  final out = <int>[];
  for (var k = n - 1; k >= 0; k--) {
    if (s == 1) out.add(run[k]);
    s = from[k][s];
  }
  return out;
}
