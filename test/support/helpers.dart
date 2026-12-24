// テストで共に使う入力
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:swing_app/core/pose/pose_series.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/data/recording.dart';
import 'package:swing_app/platform/device_gateway.dart';

String fixtureText(String name) =>
    File('test/fixtures/$name.json').readAsStringSync();

PoseSeries fixture(String name) =>
    PoseSeries.fromJson(jsonDecode(fixtureText(name)));

/// 立ち姿の関節の位置（正面、画面の幅 = 高さ、鼻 0.2・足首 0.8）。
Map<Joint, Pt> standing({Pt hand = const Pt(0.5, 0.56), double dx = 0}) {
  Pt p(double x, double y) => Pt(x + dx, y);
  return {
    Joint.nose: p(0.50, 0.20),
    Joint.leftEar: p(0.53, 0.20),
    Joint.rightEar: p(0.47, 0.20),
    Joint.leftShoulder: p(0.58, 0.30),
    Joint.rightShoulder: p(0.42, 0.30),
    Joint.leftElbow: p((hand.x + 0.58) / 2, (hand.y + 0.30) / 2),
    Joint.rightElbow: p((hand.x + 0.42) / 2, (hand.y + 0.30) / 2),
    Joint.leftWrist: p(hand.x + 0.01, hand.y),
    Joint.rightWrist: p(hand.x - 0.01, hand.y),
    Joint.leftHip: p(0.55, 0.52),
    Joint.rightHip: p(0.45, 0.52),
    Joint.leftKnee: p(0.56, 0.66),
    Joint.rightKnee: p(0.44, 0.66),
    Joint.leftAnkle: p(0.57, 0.80),
    Joint.rightAnkle: p(0.43, 0.80),
  };
}

PoseFrame frame(double t, Map<Joint, Pt> m) =>
    PoseFrame(t, {for (final e in m.entries) e.key: JointPoint(e.value, 0.9)});

PoseSeries series(List<PoseFrame> f, {double fps = 60}) => PoseSeries(
  estimator: 'test 1',
  width: 1000,
  height: 1000,
  fps: fps,
  frames: f,
);

/// 作った素振り: 構え 0〜1 秒 → トップ 2.0 → インパクト 2.3 → フィニッシュ 2.7 → 静止。
/// [follow] を false にすると、上げてからゆっくり下ろすだけ。
PoseSeries madeSwing({
  double fps = 60,
  bool follow = true,
  double seconds = 5,
  PoseFrame Function(PoseFrame)? alter,
}) {
  // 手は肩の中点（0.5, 0.3）を中心に回る。角度 0 が真下、正が画面の左（右打ちの後ろ側）
  double ease(double a, double b, double k) =>
      a + (b - a) * (1 - math.cos(math.pi * k.clamp(0, 1))) / 2;
  double angle(double t) {
    if (t < 1) return 0;
    if (t < 2) return ease(0, 110, t - 1);
    if (!follow) return ease(110, 0, (t - 2) / 1.5);
    if (t < 2.7) return ease(110, -130, (t - 2) / 0.7);
    return -130;
  }

  return series([
    for (var i = 0; i < seconds * fps; i++)
      () {
        final t = i / fps;
        final a = angle(t) * math.pi / 180;
        final f = frame(
          t,
          standing(
            hand: Pt(0.5 - 0.26 * math.sin(a), 0.3 + 0.26 * math.cos(a)),
          ),
        );
        return alter == null ? f : alter(f);
      }(),
  ], fps: fps);
}

/// 端末の代わり。
class FakeDevice implements DeviceGateway {
  FakeDevice(this.documents, {this.pose = 'front1004'});

  final Directory documents;
  String pose;
  int free = 5 * 1000 * 1000 * 1000;
  bool userCancels = false;
  DeviceFailure? captureError;
  DeviceFailure? analyzeError;
  int captures = 0;
  List<String> shared = [];

  VideoInfo get info =>
      const VideoInfo(width: 1280, height: 720, fps: 60, durationSec: 54.8);

  Future<VideoInfo?> _make(String path) async {
    captures++;
    if (captureError != null) throw captureError!;
    if (userCancels) return null;
    await File(path).writeAsBytes([1, 2, 3]);
    return info;
  }

  @override
  Future<String> documentsPath() async => documents.path;
  @override
  Future<int> freeBytes() async => free;
  @override
  Future<VideoInfo?> capture({
    required String outputPath,
    required CameraView view,
    required int seconds,
    required int countdown,
  }) => _make(outputPath);
  @override
  Future<VideoInfo?> pickVideo(String outputPath) => _make(outputPath);
  @override
  Future<void> analyze({
    required String videoPath,
    required String outputPath,
    required void Function(double) onProgress,
  }) async {
    if (analyzeError != null) throw analyzeError!;
    onProgress(0.5);
    await File('test/fixtures/$pose.json').copy(outputPath);
    onProgress(1);
  }

  @override
  Future<void> cancelAnalyze() async {}
  @override
  Future<void> share(List<String> paths) async => shared = paths;
}
