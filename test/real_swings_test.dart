// DD-003-002, DD-003-003, DD-003-011, DD-003-012, DD-003-015, DD-003-054
// （FR-003-012, FR-003-020, FR-003-022, NFR-003-021, SC-003-002）
//
// 実際の素振りの録画（2026-09-29・10-04）から求めた関節座標。
// 素振りの回数は、映像を目で見て数えた。10-04 の 38〜40 秒は「上げて下ろすだけ」で、数えない。
@Tags(['recorded'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/advice/metrics.dart';
import 'package:swing_app/core/analyze.dart';
import 'package:swing_app/core/pose/pose_series.dart';
import 'package:swing_app/core/swing/swing.dart';

import 'support/helpers.dart';

void main() {
  late final Map<String, AnalysisReport> r;

  setUpAll(() {
    r = {
      for (final n in ['front0929', 'behind0929', 'front1004', 'behind1004'])
        n: analyzeSeries(
          fixture(n),
          n.startsWith('front') ? CameraView.front : CameraView.behind,
        ),
    };
  });

  // 映像で確かめたトップの時刻
  const tops = {
    'front0929': [16.7],
    'behind0929': [13.7],
    'front1004': [8.1, 24.4, 31.8, 43.2],
    'behind1004': [8.5, 24.8, 32.1, 43.6],
  };
  tops.forEach((name, times) {
    test('$name: 素振り ${times.length} 回を過不足なく見つけ、4 局面がそろう', () {
      final swings = [for (final s in r[name]!.swings) s.swing];
      expect(swings, hasLength(times.length));
      for (var i = 0; i < times.length; i++) {
        expect(swings[i][Phase.top]!, closeTo(times[i], 0.12));
        final t = [for (final p in Phase.values) swings[i][p]];
        expect(t.contains(null), isFalse);
        expect(t[0]! < t[1]! && t[1]! < t[2]! && t[2]! < t[3]!, isTrue);
      }
    });
  });

  test('別々のカメラで撮った同じ素振りで、インパクトの時刻の差が一定（±0.03 秒）', () {
    final d = [
      for (var i = 0; i < 4; i++)
        r['front1004']!.swings[i].swing[Phase.impact]! -
            r['behind1004']!.swings[i].swing[Phase.impact]!,
    ];
    final mean = d.reduce((a, b) => a + b) / 4;
    for (final v in d) {
      expect(v, closeTo(mean, 0.03));
    }
  });

  test('同じフィニッシュの良否が、正面と後方で食い違わない', () {
    for (final (a, b) in [
      ('front0929', 'behind0929'),
      ('front1004', 'behind1004'),
    ]) {
      for (var i = 0; i < r[a]!.swings.length; i++) {
        Verdict v(String n) => r[n]!.swings[i].metrics
            .firstWhere((m) => m.kind == MetricKind.finish)
            .verdict;
        expect(v(a), v(b), reason: '$a ${i + 1} 回目');
      }
    }
  });

  test('正面の構え〜インパクトで、腰・ひざ・足首の左右が逆のコマが、補正で無くなる', () {
    var before = 0;
    var after = 0;
    for (final n in ['front0929', 'front1004']) {
      final raw = fixture(n);
      for (final s in r[n]!.swings) {
        int wrong(PoseSeries q) {
          var c = 0;
          for (final f in q.frames) {
            if (f.t < s.swing[Phase.address]! || f.t > s.swing[Phase.impact]!) {
              continue;
            }
            for (final (a, b) in const [
              (Joint.leftHip, Joint.rightHip),
              (Joint.leftKnee, Joint.rightKnee),
              (Joint.leftAnkle, Joint.rightAnkle),
            ]) {
              final p = f[a];
              final q = f[b];
              if (p != null && q != null && q.x > p.x + 0.005) c++;
            }
          }
          return c;
        }

        before += wrong(raw);
        after += wrong(r[n]!.series);
      }
    }
    expect(before, greaterThan(10));
    expect(after, 0);
  });

  test('10 秒・毎秒 120 コマ分の計算が 2 秒以内', () {
    final s = fixture('front1004');
    final part = s.withFrames(s.frames.sublist(0, 1200));
    final w = Stopwatch()..start();
    analyzeSeries(part, CameraView.front);
    expect(w.elapsedMilliseconds, lessThan(2000));
  });
}
