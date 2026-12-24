// DD-003-013（FR-003-021, NFR-003-004）
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/swing/swing.dart';

void main() {
  const auto = Swing({Phase.address: 1, Phase.top: 2, Phase.impact: 2.3});

  test('手直しを優先し、自動の値は残す。戻せる', () {
    final s = auto.withManual(Phase.top, 2.1);
    expect(s[Phase.top], 2.1);
    expect(s.auto[Phase.top], 2);
    expect(s.isManual(Phase.top), isTrue);
    expect(s.withoutManual()[Phase.top], 2);
    final back = Swing.fromJson(s.toJson());
    expect(back.auto, s.auto);
    expect(back.manual, s.manual);
  });

  test('並びが崩れる手直しは受け付けない。未検出の局面は足せる', () {
    expect(
      () => auto.withManual(Phase.top, 2.4),
      throwsA(isA<PhaseOrderException>()),
    );
    expect(
      () => auto.withManual(Phase.finish, 2.2),
      throwsA(isA<PhaseOrderException>()),
    );
    expect(auto.withManual(Phase.finish, 3)[Phase.finish], 3);
  });
}
