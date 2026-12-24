// DD-003-002（FR-003-012）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/pose/pose_series.dart';
import 'package:swing_app/core/pose/swap_fixer.dart';

import 'support/helpers.dart';

PoseFrame _swap(PoseFrame f, Joint l, Joint r) =>
    PoseFrame(f.t, {...f.joints, l: f.joints[r]!, r: f.joints[l]!});

void main() {
  test('一時的に入れ替わった左右を元に戻し、直したコマを数える', () {
    final good = madeSwing().frames;
    final bad = [
      for (var i = 0; i < good.length; i++)
        i >= 60 && i < 75
            ? _swap(good[i], Joint.leftHip, Joint.rightHip)
            : good[i],
    ];
    final r = fixSwaps(bad, 0.69);
    expect(r.swappedFrames, {for (var i = 60; i < 75; i++) i});
    for (var i = 0; i < good.length; i++) {
      expect(r.frames[i][Joint.leftHip]!.x, good[i][Joint.leftHip]!.x);
    }
    expect(r.frames[60].joints[Joint.leftHip]!.origin, PointOrigin.swapped);
  });

  test('正しい並びと、体が本当に回って左右がすれ違う動きは変えない', () {
    expect(fixSwaps(madeSwing().frames, 0.69).swappedFrames, isEmpty);
    final turn = [
      for (var i = 0; i < 120; i++)
        frame(i / 60, {
          Joint.leftHip: Pt(0.55 - i / 1200, 0.5),
          Joint.rightHip: Pt(0.45 + i / 1200, 0.5),
        }),
    ];
    expect(fixSwaps(turn, 0.69).swappedFrames, isEmpty);
  });
}
