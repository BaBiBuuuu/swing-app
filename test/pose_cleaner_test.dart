// DD-003-003, DD-003-004（FR-003-013, FR-003-015）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/pose/pose_cleaner.dart';
import 'package:swing_app/core/pose/pose_quality.dart';
import 'package:swing_app/core/pose/pose_series.dart';

import 'support/helpers.dart';

PoseSeries _still(int n, void Function(int, Map<Joint, Pt>) alter) => series([
  for (var i = 0; i < n; i++)
    () {
      final m = standing();
      alter(i, m);
      return frame(i / 60, m);
    }(),
]);

void main() {
  test('1 コマだけの飛びはねを除いて補い、補間と分かるようにする', () {
    final r = cleanPose(
      _still(60, (i, m) {
        if (i == 30) m[Joint.nose] = const Pt(0.9, 0.9);
      }),
    );
    final p = r.series.frames[30].joints[Joint.nose]!;
    expect(p.pos.x, closeTo(0.5, 1e-6));
    expect(p.origin, PointOrigin.filled);
    expect(r.removed, {30: 1});
  });

  test('0.10 秒を超える途切れは補わない', () {
    final r = cleanPose(
      _still(60, (i, m) {
        if (i >= 20 && i < 24) m.remove(Joint.leftKnee); // 5/60 秒
        if (i >= 40 && i < 50) m.remove(Joint.leftKnee);
      }),
    );
    expect(
      r.series.frames[22].joints[Joint.leftKnee]!.origin,
      PointOrigin.filled,
    );
    expect(r.series.frames[45].joints[Joint.leftKnee], isNull);
  });

  test('なめらかにしても、速い手の位置がずれない', () {
    final raw = madeSwing(fps: 120);
    final r = cleanPose(raw);
    expect(r.removed, isEmpty);
    for (var i = 0; i < raw.frames.length; i++) {
      final d = r.series.frames[i][Joint.leftWrist]!.distanceTo(
        raw.frames[i][Joint.leftWrist]!,
      );
      expect(d, lessThan(0.004), reason: '${raw.frames[i].t} 秒');
    }
  });

  test('品質は、推定・補間・左右の直しを区間の中だけで数える', () {
    final r = cleanPose(
      _still(60, (i, m) {
        if (i >= 30) m.remove(Joint.leftAnkle);
      }),
    );
    expect(measureQuality(r, [(0, 0.4)]).measuredRatio, 1);
    expect(measureQuality(r, [(0, 0.4)]).level, QualityLevel.good);
    expect(measureQuality(r, []).measuredRatio, lessThan(1));
    expect(measureQuality(r, [(90, 91)]).level, QualityLevel.poor);
  });
}
