// DD-003-021 撮影から結果までの流れ / DD-003-013 局面の手直し
// （FR-003-002, FR-003-005, FR-003-016, FR-003-021, NFR-003-022）
import 'dart:io';
import 'dart:isolate';

import '../core/advice/advice.dart';
import '../core/advice/metrics.dart';
import '../core/analyze.dart';
import '../core/pose/pose_series.dart';
import '../core/swing/swing.dart';
import '../data/json_file.dart';
import '../data/recording.dart';
import '../data/recording_store.dart';
import '../data/settings.dart';
import '../platform/device_gateway.dart';

/// 画面に渡す、収録 1 つ分の結果。
class RecordingResult {
  const RecordingResult(this.recording, this.report, this.changes);
  final Recording recording;
  final AnalysisReport report;

  /// 前回との差（測れたものだけ）。
  final Map<MetricKind, MetricChange> changes;
}

class AnalysisService {
  AnalysisService(this.device, this.store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final DeviceGateway device;
  final RecordingStore store;
  final DateTime Function() _now;

  /// 撮影の前に要る空き（バイト）。
  static const requiredFreeBytes = 1000 * 1000 * 1000;

  /// 撮影して収録として残す。やめたら null。
  Future<Recording?> capture(CameraView view, AppSettings settings) => _create(
    view,
    settings,
    'camera',
    (path) => device.capture(
      outputPath: path,
      view: view,
      seconds: settings.recordSeconds,
      countdown: settings.countdownSeconds,
    ),
  );

  /// 写真ライブラリの動画を収録として残す。やめたら null。
  Future<Recording?> importVideo(CameraView view, AppSettings settings) =>
      _create(view, settings, 'import', device.pickVideo);

  Future<Recording?> _create(
    CameraView view,
    AppSettings settings,
    String source,
    Future<VideoInfo?> Function(String path) make,
  ) async {
    if (await device.freeBytes() < requiredFreeBytes) {
      throw DeviceFailure.fromCode('low_space');
    }
    final temp = await store.beginNew();
    try {
      final info = await make('${temp.path}/video.mov');
      if (info == null) return null;
      final at = _now();
      return await store.commitNew(
        temp,
        Recording.create(
          id: RecordingStore.newId(at),
          createdAt: at,
          view: view,
          source: source,
          video: info,
          heightCm: settings.heightCm!,
        ),
      );
    } finally {
      // 収録になっていれば、仮のフォルダはもう無い
      await store.abandonNew(temp);
    }
  }

  /// 骨格推定からやり直す。
  Future<RecordingResult> analyze(
    Recording r, {
    required void Function(double) onProgress,
  }) async {
    await device.analyze(
      videoPath: store.videoFile(r).path,
      outputPath: store.poseFile(r.id).path,
      onProgress: onProgress,
    );
    return _compute(r, null, save: true);
  }

  /// 解析済みなら結果を返す。まだなら null。
  Future<RecordingResult?> open(StoredRecording item) async {
    if (!store.poseFile(item.id).existsSync()) return null;
    // 開くだけでは書き直さない。まだ解析の記録が無いときだけ残す
    final first = item.analysis == null && item.analysisError == null;
    return _compute(item.recording, item.analysis?.swings, save: first);
  }

  /// 局面を直して計算し直す。[time] が null なら自動の値に戻す。
  Future<RecordingResult> editPhase(
    RecordingResult now,
    int index, {
    Phase? phase,
    double? time,
  }) {
    final swings = [for (final s in now.report.swings) s.swing];
    swings[index] = phase == null || time == null
        ? swings[index].withoutManual()
        : swings[index].withManual(phase, time);
    return _compute(now.recording, swings, save: true);
  }

  Future<RecordingResult> _compute(
    Recording r,
    List<Swing>? known, {
    required bool save,
  }) async {
    final path = store.poseFile(r.id).path;
    final view = r.view;
    final height = r.heightCm;
    final report = await runCompute(() async {
      final raw = PoseSeries.fromJson(await readJson(File(path)));
      return analyzeSeries(raw, view, known: known, heightCm: height);
    });
    if (save) await _save(r, report);
    final before = await store.previousOf(r);
    return RecordingResult(r, report, {
      for (final m in report.summary)
        m.kind: ?compareWith(m, before?.metrics[m.kind.name]),
    });
  }

  Future<void> _save(Recording r, AnalysisReport report) async {
    final item = await store.load(r.id);
    if (item is StoredRecording && item.analysisError != null) {
      await store.keepUnreadableAnalysis(r.id);
    }
    await store.saveAnalysis(
      r.id,
      SavedAnalysis(
        swings: [for (final s in report.swings) s.swing],
        topIssue: report.top?.kind.label,
        metrics: {
          for (final m in report.summary)
            if (m.median != null) m.kind.name: m.median!,
        },
        // 書き直しても、知らない項目を失わない
        extra: item is StoredRecording
            ? item.analysis?.extra ?? const {}
            : const {},
      ),
    );
  }

  /// 画面を止めないように別の isolate で計算する。
  static Future<T> runCompute<T>(Future<T> Function() f) => Isolate.run(f);
}
