// DD-003-020 端末の受け口（FR-003-005, FR-003-016, FR-003-043）
import 'dart:async';

import 'package:flutter/services.dart';

import '../core/swing/swing.dart';
import '../data/recording.dart';

/// 端末側の失敗。[title] は何が起きたか、[remedy] はどうすればよいか。
class DeviceFailure implements Exception {
  const DeviceFailure(this.code, this.title, this.remedy);

  factory DeviceFailure.fromCode(String code, [String? detail]) {
    final known = _texts[code];
    if (known != null) return DeviceFailure(code, known.$1, known.$2);
    return DeviceFailure(
      code,
      'うまくいきませんでした',
      'もう一度試してください。続くときは、この文を控えて知らせてください: ${detail ?? code}',
    );
  }

  static const _texts = {
    'camera_denied': (
      'カメラを使う許可がありません',
      'iPhone の「設定」→「スイング解析」→「カメラ」をオンにしてください。',
    ),
    'no_camera': ('背面カメラを使えません', 'ほかのカメラのアプリを閉じて、もう一度試してください。'),
    'low_space': ('空き容量が足りません', '不要な写真やアプリを消して、1 GB 以上空けてください。'),
    'interrupted': ('撮影が中断されました', '電話や別のアプリで止まりました。もう一度撮影してください。'),
    'bad_video': ('動画を読めませんでした', '別の動画を選ぶか、撮り直してください。'),
    'cancelled': ('解析を中止しました', '動画は残っています。あとで解析できます。'),
  };

  final String code;
  final String title;
  final String remedy;

  @override
  String toString() => '$title（$code）';
}

abstract interface class DeviceGateway {
  Future<String> documentsPath();
  Future<int> freeBytes();

  /// 撮影する。利用者がやめたら null。
  Future<VideoInfo?> capture({
    required String outputPath,
    required CameraView view,
    required int seconds,
    required int countdown,
  });

  /// 写真ライブラリの動画を写す。利用者がやめたら null。
  Future<VideoInfo?> pickVideo(String outputPath);

  /// 骨格推定。[onProgress] は 0〜1。
  Future<void> analyze({
    required String videoPath,
    required String outputPath,
    required void Function(double) onProgress,
  });

  Future<void> cancelAnalyze();
  Future<void> share(List<String> paths);
}

class ChannelDeviceGateway implements DeviceGateway {
  const ChannelDeviceGateway();

  static const channel = MethodChannel('swing_app/device');
  static const progress = EventChannel('swing_app/progress');

  /// 解析する最大のコマ数（毎秒）。
  static const maxFps = 120;

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      throw DeviceFailure.fromCode(e.code, e.message);
    } on MissingPluginException {
      throw DeviceFailure.fromCode('failed', '端末の機能 $method がありません');
    }
  }

  @override
  Future<String> documentsPath() async =>
      (await _call<String>('documentsPath'))!;

  @override
  Future<int> freeBytes() async => (await _call<int>('freeBytes')) ?? 0;

  Future<VideoInfo?> _video(String method, Map<String, Object?> args) async {
    final m = await _call<Object?>(method, args);
    if (m == null) return null;
    try {
      return VideoInfo.fromJson(m);
    } on FormatException catch (e) {
      throw DeviceFailure.fromCode('bad_video', e.message);
    }
  }

  @override
  Future<VideoInfo?> capture({
    required String outputPath,
    required CameraView view,
    required int seconds,
    required int countdown,
  }) => _video('capture', {
    'outputPath': outputPath,
    'view': view.name,
    'seconds': seconds,
    'countdown': countdown,
  });

  @override
  Future<VideoInfo?> pickVideo(String outputPath) =>
      _video('pickVideo', {'outputPath': outputPath});

  @override
  Future<void> analyze({
    required String videoPath,
    required String outputPath,
    required void Function(double) onProgress,
  }) async {
    final sub = progress.receiveBroadcastStream().listen(
      (v) => onProgress((v as num).toDouble().clamp(0, 1)),
      onError: (_) {}, // 進み具合が届かなくても解析は続ける
    );
    try {
      await _call<Object?>('analyze', {
        'videoPath': videoPath,
        'outputPath': outputPath,
        'maxFps': maxFps,
      });
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> cancelAnalyze() => _call<void>('cancelAnalyze');

  @override
  Future<void> share(List<String> paths) =>
      _call<void>('share', {'paths': paths});
}
