# データ形式: iPhone 1 台でのスイング解析（ver2）

書類フォルダの `recordings/<収録ID>/` に、収録ごとに 1 つのフォルダを作る。

| ファイル | 中身 | 書き換え |
|---|---|---|
| `recording.json` | 収録の情報。センサの記録への参照 | 作ったあとは書き換えない |
| `video.mov` | 動画 | しない |
| `pose.json` | 骨格推定の**生の**結果 | 解析のやり直しのときだけ置き換える |
| `analysis.json` | 素振り・局面（自動／手直し）・指標の控え | 解析と手直しのたび |
| `sensors/*.json` | センサの記録（将来） | しない |

設定は `Documents/settings.json`。

共通の決まり: 先頭に `format`（種類）と `version`（整数）。読む側が知っている版より新しければ開かず、消さず、理由を示す。
知らない項目は残す。時刻はすべて「動画の先頭を 0 とする秒」。

## 1. recording.json（`swing.recording` 版 1）

| 項目 | 型 | 説明 |
|---|---|---|
| `id` | 文字列 | `yyyyMMdd-HHmmss-SSS`。フォルダ名と同じ |
| `createdAt` | 文字列 | ISO 8601 |
| `view` | `front` / `behind` | 撮影方向 |
| `source` | `camera` / `import` | |
| `video` | `{file, width, height, fps, durationSec}` | 向きを直したあとの幅・高さ |
| `heightCm` | 数 | そのときの身長 |
| `sensors` | 配列 | §4 の参照 `{id, kind, mount, file, clock}`。無ければ空 |

## 2. pose.json（`swing.pose` 版 1）

| 項目 | 説明 |
|---|---|
| `estimator` | `{name, version}` |
| `video` | `{width, height, fps, durationSec}`。`fps` は解析したコマ数 |
| `frames[]` | `{t, j2, j3}` |
| `j2` | `関節名 → [x, y, 確からしさ]`。x・y は 0〜1、**左上が原点** |
| `j3` | `関節名 → [x, y, z]`（メートル、腰の中点が原点、y は上が正）。数コマに 1 回だけ。無ければ省く |

関節名: `nose leftEar rightEar leftShoulder rightShoulder leftElbow rightElbow leftWrist rightWrist leftHip rightHip
leftKnee rightKnee leftAnkle rightAnkle`（左右は写っている本人の左右）

## 3. analysis.json（`swing.analysis` 版 1）

| 項目 | 説明 |
|---|---|
| `swings[]` | `{auto: {address, top, impact, finish}, manual: {…}}`。時刻か `null`。`manual` は直した局面だけ |
| `summary` | 一覧表示用の控え `{swingCount, topIssue}` |
| `metrics` | 前回との比較用の控え `指標名 → 数` |

## 4. sensors/*.json（`swing.sensor` 版 1。将来用）

| 項目 | 説明 |
|---|---|
| `kind` | 種類（例 `imu9`） |
| `mount` | 取り付け位置（例 `leadHand`） |
| `clock` | `{offsetSec, rate}`。`映像の時刻 = センサの時刻 × rate + offsetSec` |
| `channels` | 列の名前と単位（例 `["ax:m/s2", …, "gx:deg/s", …, "mx:uT", …]`） |
| `samples[]` | `[センサの時刻, 値, …]` |
