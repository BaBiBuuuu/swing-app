// DD-003-018（FR-003-014, FR-003-026）
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/advice/metrics.dart';
import 'package:swing_app/core/advice/rotation.dart';
import 'package:swing_app/core/pose/pose_series.dart';
import 'package:swing_app/core/swing/swing.dart';

import 'support/helpers.dart';

void main() {
  const w = Swing({Phase.address: 1, Phase.top: 2});
  PoseFrame turned(double t, double pelvis, double chest) {
    (Pt3, Pt3) line(double deg) {
      final a = deg * math.pi / 180;
      final p = Pt3(math.cos(a), 0, math.sin(a));
      return (p, Pt3(-p.x, 0, -p.z));
    }

    final (lh, rh) = line(pelvis);
    final (ls, rs) = line(chest);
    return PoseFrame(t, const {}, {
      Joint.leftHip: lh,
      Joint.rightHip: rh,
      Joint.leftShoulder: ls,
      Joint.rightShoulder: rs,
    });
  }

  test('アドレスからトップまでの向きの変化。±180 度をまたいでもよい', () {
    final r = rotationReference(
      series([turned(1, 170, 160), turned(2, 170 + 45, 160 + 90)]),
      w,
    )!;
    expect(r.pelvis, closeTo(45, 1e-6));
    expect(r.chest, closeTo(90, 1e-6));
  });

  test('3 次元の点が無ければ出さない。良否の指標に回旋は無い', () {
    expect(rotationReference(madeSwing(), w), isNull);
    expect(MetricKind.values.any((k) => k.label.contains('回旋')), isFalse);
  });
}
