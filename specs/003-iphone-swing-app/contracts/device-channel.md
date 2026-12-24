# 端末の機能の受け口（Dart ⇔ Swift）

MethodChannel `swing_app/device`。失敗は `FlutterError(code, message)`。

| メソッド | 引数 | 戻り値 |
|---|---|---|
| `documentsPath` | — | 文字列 |
| `freeBytes` | — | 整数 |
| `capture` | `{outputPath, view, seconds, countdown}` | `{width, height, fps, durationSec}`。やめたら `null` |
| `pickVideo` | `{outputPath}` | 同上 |
| `analyze` | `{videoPath, outputPath, maxFps}` | `{frames, seconds}` |
| `cancelAnalyze` | — | — |
| `share` | `{paths}` | — |

EventChannel `swing_app/progress`: 解析の進み具合（0〜1 の小数）。

失敗の符号: `camera_denied` `no_camera` `low_space` `interrupted` `bad_video` `cancelled` `failed`
