// DD-003-020（FR-003-005, FR-003-016, FR-003-043）
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/platform/device_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const device = ChannelDeviceGateway();
  final calls = <MethodCall>[];

  void answer(Object? Function(MethodCall) f) {
    calls.clear();
    messenger.setMockMethodCallHandler(ChannelDeviceGateway.channel, (c) async {
      calls.add(c);
      return f(c);
    });
  }

  tearDown(
    () =>
        messenger.setMockMethodCallHandler(ChannelDeviceGateway.channel, null),
  );

  test('撮影の引数と戻り値が contracts/device-channel.md のとおり', () async {
    answer(
      (_) => {'width': 1080, 'height': 1920, 'fps': 119.9, 'durationSec': 20.0},
    );
    final v = await device.capture(
      outputPath: '/x.mov',
      view: CameraView.behind,
      seconds: 20,
      countdown: 10,
    );
    expect(v!.fps, 119.9);
    expect(calls.single.arguments, {
      'outputPath': '/x.mov',
      'view': 'behind',
      'seconds': 20,
      'countdown': 10,
    });
    answer((_) => null);
    expect(await device.pickVideo('/y.mov'), isNull);
  });

  test('失敗の符号が、直し方つきの文になる', () async {
    for (final code in [
      'camera_denied', 'no_camera', 'low_space', 'interrupted',
      'bad_video', 'cancelled', 'failed', //
    ]) {
      answer((_) => throw PlatformException(code: code, message: '詳しい理由'));
      try {
        await device.freeBytes();
        fail('失敗するはず');
      } on DeviceFailure catch (e) {
        expect(e.code, code);
        expect(e.title, isNotEmpty);
        expect(e.remedy, isNotEmpty);
      }
    }
  });
}
