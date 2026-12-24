// DD-003-033, DD-003-050（FR-003-050〜053, SC-003-007）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/app/analysis_service.dart';
import 'package:swing_app/core/motion/motion_source.dart';
import 'package:swing_app/core/motion/sensor_stream.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/data/recording_store.dart';
import 'package:swing_app/data/settings.dart';

import 'support/helpers.dart';

/// 将来の 9 軸センサのつもりの実装。受け口だけで足せることを確かめる。
class _FakeImu implements MotionSource {
  @override
  String get id => 'leadHandImu';
  @override
  MotionSourceState state = MotionSourceState.disconnected;
  @override
  Stream<MotionSourceState> get states => const Stream.empty();
  @override
  Future<void> connect() async => state = MotionSourceState.ready;
  @override
  Future<void> disconnect() async => state = MotionSourceState.disconnected;
  @override
  Future<void> start() async => state = MotionSourceState.recording;
  @override
  Future<SensorStream> stop() async => SensorStream(
    kind: 'imu9',
    mount: 'leadHand',
    clock: const SensorClock(offsetSec: -100, rate: 1.0001),
    channels: const [
      'ax:m/s2', 'ay:m/s2', 'az:m/s2',
      'gx:deg/s', 'gy:deg/s', 'gz:deg/s',
      'mx:uT', 'my:uT', 'mz:uT', //
    ],
    samples: [
      for (var i = 0; i < 5; i++)
        [100 + i / 200, for (var k = 0; k < 9; k++) i * k / 7],
    ],
  );
}

void main() {
  test('時計は行って戻る', () {
    const c = SensorClock(offsetSec: -99.5, rate: 1.0002);
    expect(c.toSensor(c.toVideo(101.25)), closeTo(101.25, 1e-9));
  });

  test('9 軸の記録を書いて読める。列の数や時刻がおかしければ拒む', () async {
    final s = await _FakeImu().stop();
    final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>;
    final r = SensorStream.fromJson(json);
    expect(r.samples, s.samples);
    expect(r.clock.toVideo(100), closeTo(0.01, 1e-9));
    for (final bad in [
      [
        [1.0, 2.0],
      ],
      [
        [2.0, for (var i = 0; i < 9; i++) 0.0],
        [1.0, for (var i = 0; i < 9; i++) 0.0],
      ],
    ]) {
      expect(
        () => SensorStream.fromJson({...json, 'samples': bad}),
        throwsFormatException,
      );
    }
  });

  test(
    '知らない種類のセンサが付いた収録を開いて局面を直しても、センサの記録が 1 バイトも変わらない',
    tags: 'recorded',
    () async {
      final dir = Directory.systemTemp.createTempSync('swing');
      addTearDown(() => dir.deleteSync(recursive: true));
      final service = AnalysisService(FakeDevice(dir), RecordingStore(dir));
      final r = (await service.capture(
        CameraView.front,
        const AppSettings(heightCm: 178),
      ))!;

      // 将来の版が書いたつもりの内容を足す
      final file = service.store.recordingFile(r.id);
      final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      json['sensors'] = [
        {
          'id': 'x',
          'kind': '未知の種類',
          'file': 'sensors/x.json',
          '未知': [1, 2],
        },
      ];
      json['未知の項目'] = {'a': 1};
      file.writeAsStringSync(jsonEncode(json));
      final sensor = File('${service.store.folder(r.id).path}/sensors/x.json')
        ..createSync(recursive: true)
        ..writeAsBytesSync([for (var i = 0; i < 256; i++) i]);
      final before = (file.readAsBytesSync(), sensor.readAsBytesSync());

      final item = (await service.store.load(r.id)) as StoredRecording;
      expect(item.recording.sensors, hasLength(1));
      final a = await service.analyze(item.recording, onProgress: (_) {});
      final top = a.report.swings.first.swing[Phase.top]!;
      await service.editPhase(a, 0, phase: Phase.top, time: top - 0.1);

      expect(file.readAsBytesSync(), before.$1);
      expect(sensor.readAsBytesSync(), before.$2);
    },
  );

  test('解析の記録の知らない項目も、書き直しで残る', tags: 'recorded', () async {
    final dir = Directory.systemTemp.createTempSync('swing');
    addTearDown(() => dir.deleteSync(recursive: true));
    final service = AnalysisService(FakeDevice(dir), RecordingStore(dir));
    final r = (await service.capture(
      CameraView.front,
      const AppSettings(heightCm: 178),
    ))!;
    final a = await service.analyze(r, onProgress: (_) {});
    final file = service.store.analysisFile(r.id);
    final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    file.writeAsStringSync(
      jsonEncode({
        ...json,
        'imuMetrics': [1, 2],
      }),
    );
    await service.editPhase(a, 0);
    expect((jsonDecode(file.readAsStringSync()) as Map)['imuMetrics'], [1, 2]);
  });
}
