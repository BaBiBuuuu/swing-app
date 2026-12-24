// DD-003-001（FR-003-010, FR-003-013, FR-003-014）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/pose/pose_series.dart';

Map<String, Object?> _json(List<Object?> frames, {Object? version = 1}) => {
  'format': 'swing.pose',
  'version': version,
  'estimator': {'name': 'x', 'version': '1'},
  'video': {'width': 1080, 'height': 1920, 'fps': 120, 'durationSec': 1},
  'frames': frames,
};

void main() {
  test('横の値に縦横比を掛けて縮尺をそろえ、確からしさの低い点は無いものとする', () {
    final s = PoseSeries.fromJson(
      _json([
        {
          't': 0,
          'j2': {
            'nose': [0.5, 0.25, 0.9],
            'leftWrist': [0.1, 0.1, 0.29],
            'tail': [0, 0, 1],
          },
          'j3': {
            'leftHip': [0.1, 0, 0.2],
          },
        },
      ]),
    );
    expect(s.frames.single[Joint.nose]!.x, closeTo(0.5 * 1080 / 1920, 1e-9));
    expect(s.frames.single[Joint.leftWrist], isNull);
    expect(s.frames.single.joints3[Joint.leftHip]!.z, 0.2);
  });

  for (final (name, bad) in <(String, Object?)>[
    ('種類が違う', {'format': 'other'}),
    ('新しい版', _json([], version: 2)),
    (
      '時刻が戻る',
      _json([
        {'t': 1},
        {'t': 1},
      ]),
    ),
    (
      '数でない値',
      _json([
        {
          't': 0,
          'j2': {
            'nose': ['a', 0, 1],
          },
        },
      ]),
    ),
    ('形が違う', [1, 2]),
  ]) {
    test('$nameときは FormatException', () {
      expect(() => PoseSeries.fromJson(bad), throwsFormatException);
    });
  }

  test('いちばん近いコマを返す', () {
    final s = PoseSeries.fromJson(
      _json([
        {'t': 0},
        {'t': 1},
        {'t': 2},
      ]),
    );
    expect(
      [s.indexAt(-1), s.indexAt(0.4), s.indexAt(0.6), s.indexAt(9)],
      [0, 0, 1, 2],
    );
  });
}
