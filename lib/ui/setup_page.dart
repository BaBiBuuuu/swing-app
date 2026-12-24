// DD-003-041 撮る前の画面（FR-003-002, FR-003-006）
import 'package:material_ui/material_ui.dart';

import '../core/swing/swing.dart';
import 'common.dart';

class SetupPage extends StatefulWidget {
  const SetupPage({super.key, required this.camera});

  /// 撮影なら true、動画を選ぶなら false。
  final bool camera;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  CameraView _view = CameraView.front;

  @override
  Widget build(BuildContext context) {
    final front = _view == CameraView.front;
    return Scaffold(
      appBar: AppBar(title: Text(widget.camera ? '撮る向き' : '動画の向き')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.pop(context, _view),
            child: Text(widget.camera ? 'カメラを開く' : '動画を選ぶ'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              for (final v in CameraView.values)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: v == CameraView.front ? 6 : 0,
                      left: v == CameraView.front ? 0 : 6,
                    ),
                    child: _ViewCard(
                      v,
                      selected: v == _view,
                      onTap: () => setState(() => _view = v),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_view.label}で分かること',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  front
                      ? 'テンポ・頭の動き・腰の横移動・振りの大きさ・フィニッシュ'
                      : 'テンポ・前傾の維持・頭の上下・振りの大きさ・フィニッシュ',
                ),
              ],
            ),
          ),
          if (widget.camera)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '置き方',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    front
                        ? '1. おなかの正面に、2.5〜3 m 離して置く'
                        : '1. 右手側の真横に、2.5〜3 m 離して置く。\n　 つま先の線の延長上で、体の前の手が見える位置',
                  ),
                  const Text('2. iPhone は縦向き、高さは腰のあたり（約 90 cm）'),
                  const Text('3. 画面を自分に向けず、背面カメラを自分に向ける'),
                  const Text('4. 全身が入ると「全身が映っています」と声で知らせます'),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewCard extends StatelessWidget {
  const _ViewCard(this.view, {required this.selected, required this.onTap});
  final CameraView view;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      label: view.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? color : const Color(0xFFCFD8DC),
              width: selected ? 3 : 1,
            ),
          ),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: CustomPaint(painter: _TopViewPainter(view, color)),
              ),
              Text(
                view.label,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: selected ? color : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 上から見た図。体はいつも下を向く（つま先が下）。右打ちなので目標は体の左 = 図の右。
class _TopViewPainter extends CustomPainter {
  const _TopViewPainter(this.view, this.color);
  final CameraView view;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final body = Paint()..color = const Color(0xFF455A64);
    final light = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final person = view == CameraView.front
        ? Offset(w * 0.5, w * 0.28)
        : Offset(w * 0.68, w * 0.42);
    // iPhone の位置: 正面 = つま先の側（下）、後方 = 右手の側（左）
    final phone = view == CameraView.front
        ? Offset(w * 0.5, w * 0.86)
        : Offset(w * 0.1, w * 0.5);
    final d = person - phone;
    final n = Offset(-d.dy, d.dx) / d.distance * w * 0.24;
    canvas.drawPath(
      Path()
        ..moveTo(phone.dx, phone.dy)
        ..lineTo(person.dx + n.dx, person.dy + n.dy)
        ..lineTo(person.dx - n.dx, person.dy - n.dy)
        ..close(),
      light,
    );
    // 足（つま先が下）
    for (final s in const [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: person + Offset(s * w * 0.1, w * 0.08),
          width: w * 0.06,
          height: w * 0.15,
        ),
        body,
      );
    }
    // 肩と頭
    canvas.drawOval(
      Rect.fromCenter(center: person, width: w * 0.34, height: w * 0.13),
      body,
    );
    canvas.drawCircle(
      person + Offset(0, w * 0.02),
      w * 0.065,
      Paint()..color = const Color(0xFFFFCC80),
    );
    // iPhone
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: phone,
          width: view == CameraView.front ? w * 0.18 : w * 0.07,
          height: view == CameraView.front ? w * 0.07 : w * 0.18,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TopViewPainter old) =>
      old.view != view || old.color != color;
}
