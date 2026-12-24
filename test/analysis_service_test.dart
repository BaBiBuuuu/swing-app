// DD-003-013, DD-003-021
// （FR-003-002, FR-003-005, FR-003-016, FR-003-021, NFR-003-003, NFR-003-004）
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/app/analysis_service.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/data/recording_store.dart';
import 'package:swing_app/data/settings.dart';
import 'package:swing_app/platform/device_gateway.dart';

import 'support/helpers.dart';

void main() {
  late Directory dir;
  late FakeDevice device;
  late AnalysisService service;
  var now = DateTime(2026, 12, 24, 10);
  const settings = AppSettings(heightCm: 178);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('swing');
    device = FakeDevice(dir);
    service = AnalysisService(
      device,
      RecordingStore(dir),
      now: () => now = now.add(const Duration(minutes: 1)),
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<StoredRecording> only() async =>
      (await service.store.list()).single as StoredRecording;

  test('撮影 → 解析 → 保存。開き直しても同じ結果で、ファイルは書き直さない', tags: 'recorded', () async {
    final r = (await service.capture(CameraView.front, settings))!;
    final seen = <double>[];
    final a = await service.analyze(r, onProgress: seen.add);
    expect(a.report.swings, hasLength(4));
    expect(seen, [0.5, 1]);
    final item = await only();
    expect(item.recording.view, CameraView.front);
    expect(item.analysis!.swings, hasLength(4));
    final file = service.store.analysisFile(r.id);
    final text = file.readAsStringSync();
    final b = (await service.open(item))!;
    expect(b.report.swings.first.swing.auto, a.report.swings.first.swing.auto);
    expect(file.readAsStringSync(), text);
  });

  test('やめたら何も残らない。失敗は理由つきで返り、仮のフォルダも残らない', () async {
    device.userCancels = true;
    expect(await service.importVideo(CameraView.behind, settings), isNull);
    device
      ..userCancels = false
      ..captureError = DeviceFailure.fromCode('interrupted');
    await expectLater(
      service.capture(CameraView.front, settings),
      throwsA(isA<DeviceFailure>()),
    );
    expect(service.store.root.listSync(), isEmpty);
  });

  test('空き容量が足りなければ、撮影を始めない', () async {
    device.free = 1000;
    await expectLater(
      service.capture(CameraView.front, settings),
      throwsA(isA<DeviceFailure>().having((e) => e.code, 'code', 'low_space')),
    );
    expect(device.captures, 0);
  });

  test('解析に失敗しても収録は残り、やり直せる', tags: 'recorded', () async {
    final r = (await service.capture(CameraView.front, settings))!;
    device.analyzeError = DeviceFailure.fromCode('cancelled');
    await expectLater(
      service.analyze(r, onProgress: (_) {}),
      throwsA(isA<DeviceFailure>()),
    );
    expect(await service.open(await only()), isNull);
    device.analyzeError = null;
    expect(
      (await service.analyze(r, onProgress: (_) {})).report.swings,
      hasLength(4),
    );
  });

  test('局面を直すと指標が変わり、自動の値は残り、戻せる', tags: 'recorded', () async {
    final r = (await service.capture(CameraView.front, settings))!;
    final a = await service.analyze(r, onProgress: (_) {});
    final top = a.report.swings.first.swing[Phase.top]!;
    final b = await service.editPhase(a, 0, phase: Phase.top, time: top - 0.2);
    expect(
      b.report.swings.first.metrics.first.value,
      isNot(a.report.swings.first.metrics.first.value),
    );
    final saved = (await only()).analysis!.swings.first;
    expect(saved.auto[Phase.top], top);
    expect(saved.manual[Phase.top], top - 0.2);
    final c = await service.editPhase(b, 0);
    expect(c.report.swings.first.swing[Phase.top], top);
  });

  test('読めない解析の記録は、計算し直すときに別の名前で残す', tags: 'recorded', () async {
    final r = (await service.capture(CameraView.front, settings))!;
    await service.analyze(r, onProgress: (_) {});
    service.store.analysisFile(r.id).writeAsStringSync('こわれた');
    final item = await only();
    expect(item.analysisError, isNotNull);
    await service.open(item);
    expect(service.store.analysisFile(r.id).readAsStringSync(), 'こわれた');
    await service.analyze(r, onProgress: (_) {});
    expect(
      File('${service.store.folder(r.id).path}/analysis.unreadable-1.json')
          .readAsStringSync(),
      'こわれた',
    );
    expect((await only()).analysis, isNotNull);
  });

  test('2 件目には前回との差が付く', tags: 'recorded', () async {
    for (var i = 0; i < 2; i++) {
      final r = (await service.capture(CameraView.front, settings))!;
      final a = await service.analyze(r, onProgress: (_) {});
      expect(a.changes.isEmpty, i == 0);
    }
  });
}
