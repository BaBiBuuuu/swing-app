// DD-003-010, DD-003-011, DD-003-012, DD-003-014（FR-003-020, FR-003-024）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/pose/pose_series.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/core/swing/swing_detector.dart';

import 'support/helpers.dart';

void main() {
  for (final fps in [30.0, 60.0, 120.0]) {
    test('毎秒 ${fps.round()} コマで、作った素振りの局面を見つける', () {
      final d = detectSwings(madeSwing(fps: fps), CameraView.front);
      final s = d.swings.single;
      expect(s[Phase.address]!, closeTo(1.1, 0.15));
      expect(s[Phase.top]!, closeTo(2.05, 0.08));
      expect(s[Phase.impact]!, closeTo(2.34, 0.05));
      expect(s[Phase.finish]!, inInclusiveRange(2.6, 2.9));
    });
  }

  test('上げて下ろすだけの動きは数えない', () {
    final d = detectSwings(madeSwing(follow: false), CameraView.front);
    expect(d.swings, isEmpty);
    expect(d.reason, NoSwingReason.noFollow);
  });

  test('歩きながらの動きは数えない', () {
    final walking = madeSwing(
      alter: (f) => PoseFrame(f.t, {
        for (final e in f.joints.entries)
          e.key: e.value.copyWith(pos: e.value.pos + Pt(f.t * 0.2, 0)),
      }),
    );
    expect(detectSwings(walking, CameraView.front).swings, isEmpty);
  });

  test('見つからない理由を区別する', () {
    NoSwingReason? why(PoseSeries s) =>
        detectSwings(s, CameraView.front).reason;
    PoseSeries still(void Function(Map<Joint, Pt>) alter) => series([
      for (var i = 0; i < 60; i++)
        () {
          final m = standing();
          alter(m);
          return frame(i / 60, m);
        }(),
    ]);
    expect(why(series([])), NoSwingReason.noPerson);
    expect(why(still((m) => m.clear())), NoSwingReason.noPerson);
    expect(
      why(
        still(
          (m) => m
            ..remove(Joint.leftWrist)
            ..remove(Joint.rightWrist),
        ),
      ),
      NoSwingReason.noHands,
    );
    expect(why(still((m) {})), NoSwingReason.noRaise);
  });
}
