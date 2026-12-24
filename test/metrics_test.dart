// DD-003-015（FR-003-022, FR-003-024）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/advice/metrics.dart';
import 'package:swing_app/core/pose/pose_series.dart';
import 'package:swing_app/core/swing/swing.dart';

import 'support/helpers.dart';

const _w = Swing({
  Phase.address: 1,
  Phase.top: 2,
  Phase.impact: 2.3,
  Phase.finish: 2.8,
});

Metric _m(PoseSeries s, MetricKind k, CameraView v, [Swing w = _w]) =>
    measureSwing(s, w, v).firstWhere((m) => m.kind == k);

/// [from] 秒より後の、選んだ関節を動かす。
PoseSeries _moved(double from, Pt by, bool Function(Joint) which) => madeSwing(
  alter: (f) => f.t < from
      ? f
      : PoseFrame(f.t, {
          for (final e in f.joints.entries)
            e.key: which(e.key)
                ? e.value.copyWith(pos: e.value.pos + by)
                : e.value,
        }),
);

bool _head(Joint j) =>
    j == Joint.nose || j == Joint.leftEar || j == Joint.rightEar;
bool _hip(Joint j) => j == Joint.leftHip || j == Joint.rightHip;
bool _shoulder(Joint j) => j == Joint.leftShoulder || j == Joint.rightShoulder;

void main() {
  const front = CameraView.front;
  const behind = CameraView.behind;

  test('テンポ', () {
    final m = _m(madeSwing(), MetricKind.tempo, front);
    expect(m.value, closeTo(1 / 0.3, 1e-9));
    expect(m.verdict, Verdict.good);
    const fast = Swing({Phase.address: 1.6, Phase.top: 2, Phase.impact: 2.3});
    expect(
      _m(madeSwing(), MetricKind.tempo, front, fast).fault,
      Fault.tempoFastBack,
    );
  });

  test('頭の動きの量と向き', () {
    final up = _m(
      _moved(1.5, const Pt(0, -0.07), _head),
      MetricKind.head,
      front,
    );
    // 頭が上がると、体の長さの基準（鼻〜足首）も 0.07 伸びる
    expect(up.value, closeTo(7 / ((0.6 + 0.07) / 0.87), 0.05));
    expect(up.fault, Fault.headUp);
    final side = _m(
      _moved(1.5, const Pt(0.07, 0), _head),
      MetricKind.head,
      front,
    );
    expect(side.fault, Fault.headSide);
    // 後方からは左右を判定しない
    expect(
      _m(
        _moved(1.5, const Pt(0.07, 0), _head),
        MetricKind.head,
        behind,
      ).verdict,
      Verdict.good,
    );
  });

  test('腰は、トップで手がある側へ動いたときだけ「直す」', () {
    // 作った素振りのトップの手は画面の左
    final away = _m(
      _moved(1.5, const Pt(-0.06, 0), _hip),
      MetricKind.sway,
      front,
    );
    expect(away.fault, Fault.sway);
    final toward = _m(
      _moved(1.5, const Pt(0.06, 0), _hip),
      MetricKind.sway,
      front,
    );
    expect(toward.verdict, Verdict.good);
  });

  test('前傾は後方だけ。起き上がりを見つける', () {
    PoseSeries lean(double after) => madeSwing(
      alter: (f) => PoseFrame(f.t, {
        for (final e in f.joints.entries)
          e.key: _shoulder(e.key)
              ? e.value.copyWith(
                  pos: e.value.pos + Pt(f.t < 1.5 ? 0.12 : after, 0),
                )
              : e.value,
      }),
    );
    expect(_m(lean(0.12), MetricKind.spine, behind).verdict, Verdict.good);
    expect(_m(lean(0.06), MetricKind.spine, behind).fault, Fault.spineUp);
    expect(_m(lean(0.18), MetricKind.spine, behind).fault, Fault.spineDown);
    expect(_m(lean(0.12), MetricKind.spine, front).verdict, Verdict.unknown);
  });

  test('振りの大きさは、測定の幅の中なら「直す」としない', () {
    final s = madeSwing();
    expect(_m(s, MetricKind.size, front).verdict, Verdict.good);
    const low = Swing({
      Phase.address: 1,
      Phase.top: 1.4,
      Phase.impact: 2.3,
      Phase.finish: 2.8,
    });
    expect(_m(s, MetricKind.size, front, low).fault, Fault.small);
  });

  test('フィニッシュ: 静止・早く動く・途中で動画が終わる', () {
    expect(_m(madeSwing(), MetricKind.finish, front).verdict, Verdict.good);
    final walk = _moved(3.3, const Pt(0.2, 0), (_) => true);
    final m = _m(walk, MetricKind.finish, front);
    expect(m.fault, Fault.noHold);
    expect(m.value, closeTo(0.5, 0.05));
    expect(
      _m(madeSwing(seconds: 3.2), MetricKind.finish, front).verdict,
      Verdict.unknown,
    );
  });

  test('点が無い・補間した点しかない・局面が未検出なら、判定せず理由を示す', () {
    final none = madeSwing(
      alter: (f) => PoseFrame(f.t, {
        for (final e in f.joints.entries)
          if (!_head(e.key)) e.key: e.value,
      }),
    );
    final filled = madeSwing(
      alter: (f) => PoseFrame(f.t, {
        for (final e in f.joints.entries)
          e.key: _head(e.key)
              ? e.value.copyWith(origin: PointOrigin.filled)
              : e.value,
      }),
    );
    for (final s in [none, filled]) {
      final m = _m(s, MetricKind.head, front);
      expect(m.verdict, Verdict.unknown);
      expect(m.reason, isNotEmpty);
    }
    for (final m in measureSwing(madeSwing(), const Swing({}), front)) {
      expect(m.verdict, Verdict.unknown, reason: m.kind.label);
      expect(m.reason, isNotEmpty);
    }
  });

  test('身長を渡すと cm を添える', () {
    final m = measureSwing(
      _moved(1.5, const Pt(0.069, 0), _head),
      _w,
      front,
      heightCm: 178,
    ).firstWhere((e) => e.kind == MetricKind.head);
    expect(m.display, contains('約 18 cm'));
  });
}
