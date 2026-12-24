// DD-003-054 補正 → 検出 → 指標 → 指摘（NFR-003-021）
import 'advice/advice.dart';
import 'advice/metrics.dart';
import 'advice/rotation.dart';
import 'pose/pose_cleaner.dart';
import 'pose/pose_quality.dart';
import 'pose/pose_series.dart';
import 'swing/swing.dart';
import 'swing/swing_detector.dart';

class SwingReport {
  const SwingReport(this.swing, this.metrics, this.rotation);
  final Swing swing;
  final List<Metric> metrics;
  final RotationReference? rotation;
}

class AnalysisReport {
  const AnalysisReport({
    required this.series,
    required this.swings,
    required this.summary,
    required this.quality,
    this.noSwing,
  });

  /// 補正したあとの骨格。
  final PoseSeries series;
  final List<SwingReport> swings;
  final List<MetricSummary> summary;
  final PoseQuality quality;
  final NoSwingReason? noSwing;

  MetricSummary? get top => topIssue(summary);
}

/// [known] を渡すと検出をせず、その局面（手直しを含む）で計算する。
AnalysisReport analyzeSeries(
  PoseSeries raw,
  CameraView view, {
  List<Swing>? known,
  double? heightCm,
}) {
  final clean = cleanPose(raw);
  final found = known == null || known.isEmpty
      ? detectSwings(clean.series, view)
      : Detection(known);
  final reports = [
    for (final w in found.swings)
      SwingReport(
        w,
        measureSwing(clean.series, w, view, heightCm: heightCm),
        rotationReference(clean.series, w),
      ),
  ];
  return AnalysisReport(
    series: clean.series,
    swings: reports,
    summary: summarize([for (final r in reports) r.metrics]),
    quality: measureQuality(clean, [
      for (final w in found.swings) (w.start, w.end),
    ]),
    noSwing: found.reason,
  );
}
