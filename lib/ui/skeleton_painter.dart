// DD-003-043 骨格を重ねる（FR-003-030, FR-003-013）
import 'package:material_ui/material_ui.dart';

import '../core/pose/pose_series.dart';

const _left = Color(0xFFFFEB3B);
const _right = Color(0xFF40C4FF);
const _center = Color(0xFF69F0AE);

const _bones = [
  (Joint.leftShoulder, Joint.rightShoulder, _center),
  (Joint.leftHip, Joint.rightHip, _center),
  (Joint.leftShoulder, Joint.leftHip, _center),
  (Joint.rightShoulder, Joint.rightHip, _center),
  (Joint.leftShoulder, Joint.leftElbow, _left),
  (Joint.leftElbow, Joint.leftWrist, _left),
  (Joint.leftHip, Joint.leftKnee, _left),
  (Joint.leftKnee, Joint.leftAnkle, _left),
  (Joint.rightShoulder, Joint.rightElbow, _right),
  (Joint.rightElbow, Joint.rightWrist, _right),
  (Joint.rightHip, Joint.rightKnee, _right),
  (Joint.rightKnee, Joint.rightAnkle, _right),
];

class SkeletonPainter extends CustomPainter {
  const SkeletonPainter(this.frame, this.aspect);

  final PoseFrame? frame;

  /// 動画の 幅÷高さ。
  final double aspect;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null) return;
    Offset at(Pt p) => Offset(p.x / aspect * size.width, p.y * size.height);
    for (final (a, b, color) in _bones) {
      final p = f[a];
      final q = f[b];
      if (p == null || q == null) continue;
      canvas.drawLine(
        at(p),
        at(q),
        Paint()
          ..color = color
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final e in f.joints.entries) {
      if (e.key == Joint.leftEar || e.key == Joint.rightEar) continue;
      final name = e.key.name;
      final filled = e.value.origin == PointOrigin.filled;
      canvas.drawCircle(
        at(e.value.pos),
        filled ? 6 : 5,
        Paint()
          ..color = name.startsWith('left')
              ? _left
              : name.startsWith('right')
              ? _right
              : _center
          // 補間した点は中抜きの丸
          ..style = filled ? PaintingStyle.stroke : PaintingStyle.fill
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(SkeletonPainter old) => old.frame != frame;
}
