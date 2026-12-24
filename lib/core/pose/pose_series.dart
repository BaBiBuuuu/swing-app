// DD-003-001 骨格の型（FR-003-010, FR-003-013, FR-003-014）
import 'dart:math' as math;

/// 関節。左右は写っている本人の左右。
enum Joint {
  nose,
  leftEar,
  rightEar,
  leftShoulder,
  rightShoulder,
  leftElbow,
  rightElbow,
  leftWrist,
  rightWrist,
  leftHip,
  rightHip,
  leftKnee,
  rightKnee,
  leftAnkle,
  rightAnkle,
}

/// 左右の組（DD-003-002 で使う）。
const List<(Joint, Joint)> jointPairs = [
  (Joint.leftEar, Joint.rightEar),
  (Joint.leftShoulder, Joint.rightShoulder),
  (Joint.leftElbow, Joint.rightElbow),
  (Joint.leftWrist, Joint.rightWrist),
  (Joint.leftHip, Joint.rightHip),
  (Joint.leftKnee, Joint.rightKnee),
  (Joint.leftAnkle, Joint.rightAnkle),
];

/// 点の由来。補間した点を、推定した点と区別する。
enum PointOrigin { measured, swapped, filled }

/// 画面上の点。y は下向きが正。
class Pt {
  const Pt(this.x, this.y);

  final double x;
  final double y;

  Pt operator +(Pt o) => Pt(x + o.x, y + o.y);
  Pt operator -(Pt o) => Pt(x - o.x, y - o.y);
  Pt operator *(double k) => Pt(x * k, y * k);
  double get length => math.sqrt(x * x + y * y);
  double distanceTo(Pt o) => (this - o).length;

  static Pt mid(Pt a, Pt b) => Pt((a.x + b.x) / 2, (a.y + b.y) / 2);
}

class JointPoint {
  const JointPoint(
    this.pos,
    this.confidence, [
    this.origin = PointOrigin.measured,
  ]);

  final Pt pos;
  final double confidence;
  final PointOrigin origin;

  JointPoint copyWith({Pt? pos, PointOrigin? origin}) =>
      JointPoint(pos ?? this.pos, confidence, origin ?? this.origin);
}

/// 3 次元の点（メートル。腰の中点が原点、y は上が正）。
class Pt3 {
  const Pt3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;
}

class PoseFrame {
  const PoseFrame(this.t, this.joints, [this.joints3 = const {}]);

  /// 動画の先頭を 0 とする秒。
  final double t;
  final Map<Joint, JointPoint> joints;
  final Map<Joint, Pt3> joints3;

  Pt? operator [](Joint j) => joints[j]?.pos;

  /// 2 点の中点。片方でも無ければ null。
  Pt? mid(Joint a, Joint b) {
    final p = this[a];
    final q = this[b];
    return p == null || q == null ? null : Pt.mid(p, q);
  }
}

class PoseSeries {
  const PoseSeries({
    required this.estimator,
    required this.width,
    required this.height,
    required this.fps,
    required this.frames,
  });

  static const format = 'swing.pose';
  static const version = 1;

  /// これ未満の確からしさの点は「無い」とみなす。
  static const minConfidence = 0.3;

  final String estimator;
  final int width;
  final int height;
  final double fps;
  final List<PoseFrame> frames;

  /// x に掛けると縦横の縮尺がそろう値。
  double get aspect => width / height;

  PoseSeries withFrames(List<PoseFrame> f) => PoseSeries(
    estimator: estimator,
    width: width,
    height: height,
    fps: fps,
    frames: f,
  );

  /// 指定の時刻にいちばん近いコマの番号。コマが無ければ -1。
  int indexAt(double t) {
    if (frames.isEmpty) return -1;
    var lo = 0;
    var hi = frames.length - 1;
    while (lo < hi) {
      final m = (lo + hi) ~/ 2;
      if (frames[m].t < t) {
        lo = m + 1;
      } else {
        hi = m;
      }
    }
    if (lo > 0 && (t - frames[lo - 1].t) <= (frames[lo].t - t)) return lo - 1;
    return lo;
  }

  /// pose.json を読む。座標は 0〜1 のまま受け取り、x に縦横比を掛けて縮尺をそろえる。
  factory PoseSeries.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('骨格の記録の形が違います');
    if (json['format'] != format) {
      throw FormatException('骨格の記録ではありません: ${json['format']}');
    }
    final v = json['version'];
    if (v is! int || v < 1) throw const FormatException('骨格の記録の版が読めません');
    if (v > version) throw FormatException('新しい版の骨格の記録です（版 $v）');
    final video = json['video'];
    final rows = json['frames'];
    if (video is! Map || rows is! List) {
      throw const FormatException('骨格の記録に video か frames がありません');
    }
    final w = _num(video['width'], 'width');
    final h = _num(video['height'], 'height');
    final fps = _num(video['fps'], 'fps');
    if (w <= 0 || h <= 0 || fps <= 0) {
      throw const FormatException('動画の大きさかコマ数が 0 以下です');
    }
    final aspect = w / h;
    final names = Joint.values.asNameMap();
    var last = double.negativeInfinity;
    final frames = <PoseFrame>[];
    for (final row in rows) {
      if (row is! Map) throw const FormatException('コマの形が違います');
      final t = _num(row['t'], 't');
      if (t <= last) throw FormatException('コマの時刻が前後しています（$t 秒）');
      last = t;
      final joints = <Joint, JointPoint>{};
      final j2 = row['j2'];
      if (j2 is Map) {
        j2.forEach((name, p) {
          final j = names[name];
          if (j == null) return; // 新しい推定器が足した関節は使わないだけ
          if (p is! List || p.length < 3) {
            throw FormatException('関節 $name の形が違います');
          }
          final c = _num(p[2], '$name');
          if (c < minConfidence) return;
          joints[j] = JointPoint(
            Pt(_num(p[0], '$name') * aspect, _num(p[1], '$name')),
            c,
          );
        });
      }
      final joints3 = <Joint, Pt3>{};
      final j3 = row['j3'];
      if (j3 is Map) {
        j3.forEach((name, p) {
          final j = names[name];
          if (j == null) return;
          if (p is! List || p.length < 3) {
            throw FormatException('3 次元の関節 $name の形が違います');
          }
          joints3[j] = Pt3(
            _num(p[0], '$name'),
            _num(p[1], '$name'),
            _num(p[2], '$name'),
          );
        });
      }
      frames.add(PoseFrame(t, joints, joints3));
    }
    final est = json['estimator'];
    return PoseSeries(
      estimator: est is Map ? '${est['name']} ${est['version']}' : '不明',
      width: w.round(),
      height: h.round(),
      fps: fps,
      frames: frames,
    );
  }

  static double _num(Object? v, String what) {
    if (v is num && v.isFinite) return v.toDouble();
    throw FormatException('$what が数ではありません: $v');
  }
}
