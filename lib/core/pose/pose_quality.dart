// DD-003-004 骨格推定の品質（FR-003-015）
import 'pose_cleaner.dart';
import 'pose_series.dart';

enum QualityLevel { good, fair, poor }

class PoseQuality {
  const PoseQuality({
    required this.measuredRatio,
    required this.filledRatio,
    required this.swappedFrames,
    required this.removedPoints,
    required this.frames,
  });

  final double measuredRatio;
  final double filledRatio;
  final int swappedFrames;
  final int removedPoints;
  final int frames;

  QualityLevel get level => measuredRatio >= 0.9 && filledRatio <= 0.05
      ? QualityLevel.good
      : measuredRatio >= 0.7
      ? QualityLevel.fair
      : QualityLevel.poor;
}

/// 品質に数える関節（耳は向きで必ず隠れるため数えない）。
final _counted = [
  for (final j in Joint.values)
    if (j != Joint.leftEar && j != Joint.rightEar) j,
];

/// [ranges] は素振りの区間（開始と終了の秒）。空なら全体。
PoseQuality measureQuality(CleanResult clean, List<(double, double)> ranges) {
  var frames = 0;
  var measured = 0;
  var filled = 0;
  var swapped = 0;
  var removed = 0;
  for (var i = 0; i < clean.series.frames.length; i++) {
    final f = clean.series.frames[i];
    if (ranges.isNotEmpty && !ranges.any((r) => f.t >= r.$1 && f.t <= r.$2)) {
      continue;
    }
    frames++;
    if (clean.swappedFrames.contains(i)) swapped++;
    removed += clean.removed[i] ?? 0;
    for (final j in _counted) {
      final p = f.joints[j];
      if (p == null) continue;
      p.origin == PointOrigin.filled ? filled++ : measured++;
    }
  }
  final total = frames * _counted.length;
  return PoseQuality(
    measuredRatio: total == 0 ? 0 : measured / total,
    filledRatio: total == 0 ? 0 : filled / total,
    swappedFrames: swapped,
    removedPoints: removed,
    frames: frames,
  );
}
