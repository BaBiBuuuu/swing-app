// DD-003-050 動きの入力源の受け口（FR-003-053）
//
// 9 軸センサなどを足すときは、このクラスを実装する。ver2 には実装を置かない。
// 手順は specs/003-iphone-swing-app/plan.md §6.4。
import 'sensor_stream.dart';

enum MotionSourceState { disconnected, connecting, ready, recording, failed }

abstract interface class MotionSource {
  /// 収録に付ける名前（例 `leadHandImu`）。ファイル名にも使う。
  String get id;

  MotionSourceState get state;
  Stream<MotionSourceState> get states;

  Future<void> connect();
  Future<void> disconnect();

  /// 撮影の開始に合わせて呼ぶ。
  Future<void> start();

  /// 撮影の終了に合わせて呼ぶ。時計は、映像の先頭を 0 秒とするように直して返す。
  Future<SensorStream> stop();
}
