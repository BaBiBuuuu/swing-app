# 使い方と ipa の作り方: iPhone 1 台でのスイング解析（ver2）

## 1. ipa を作る

この PC（Windows）では iPhone アプリをビルドできない。公開リポジトリ
[BaBiBuuuu/swing-app](https://github.com/BaBiBuuuu/swing-app) に `app/` の中身とこの機能の文書を送ると、GitHub の Mac が作る。

1. 送る（Claude に頼める）: `bash scripts/publish_github.sh <作業用の空フォルダ> "<説明>"`。送る前に、この PC で `flutter test` の全件を通す
2. 約 5 分で [Releases](https://github.com/BaBiBuuuu/swing-app/releases) に `swing_app_unsigned.ipa` が置かれる
3. 失敗すると Releases に新しい版が出ない。Claude に頼めば記録を読んで直せる

公開されるもの: アプリのソース、ipa、`specs/003-iphone-swing-app/` の文書。素振りの記録（`app/test/fixtures`）とこのリポジトリの履歴は送らない。

## 2. iPhone に入れる（AltStore）

AltStore は、別のアプリで使っているものをそのまま使う。

1. iPhone の Safari で [Releases](https://github.com/BaBiBuuuu/swing-app/releases) を開き、いちばん上の `swing_app_unsigned.ipa` をダウンロードする
2. iPhone で AltStore を開く → **My Apps** → 左上の **＋** → 「ファイル」から選ぶ
3. ホーム画面に「スイング解析」が出る

- 無料の Apple ID では、同時に入れられるのは AltStore を含めて 3 つまで
- 7 日で期限が切れる。PC で AltServer が動き、同じ Wi-Fi にいれば自動で延びる。切れても AltStore の **Refresh All** で戻り、データは残る
- 新しい ipa は上から入れる。**アプリを削除すると、撮った動画と結果も消える**

## 3. 撮る

用意: iPhone と三脚（縦に固定できるもの）。部屋は明るいほどよい。

1. 「スイング解析」を開き、**撮影する** を押す
2. 初回は身長を聞かれる。入れて **保存する**
3. **正面** か **後方** を選ぶ
   - 正面: おなかの正面に、2.5〜3 m 離して置く
   - 後方: 右手側の真横に、2.5〜3 m 離して置く
   - どちらも縦向き、高さは約 90 cm、背面カメラを自分に向ける
4. **カメラを開く** → カメラの許可を求められたら **許可**
5. 赤い **撮影を始める** を押し、立つ位置へ歩く（10 秒ある）
   - 枠が緑になり「全身が映っています」と聞こえたら位置は合っている
   - 「全身が入っていません」なら、離れる
6. 「3・2・1・どうぞ」のあと、素振りを 1〜3 回。1 回ごとに構えで 1 秒止まり、フィニッシュで 1 秒止まる
7. 20 秒で自動で終わる。あとは何も押さずに待つと、結果が出る

解析中はアプリを開いたままにする。

## 4. 結果を見る

- いちばん上の「まずはこれを直す」が、その日に直す 1 つ。下に練習の仕方がある
- **動画で見る** で骨格つきのスロー再生。「トップ」などを押すとその瞬間へ移る
- 「トップ」の位置がずれていたら、正しい所までコマ送りし、**位置がずれているときは直す** → **ここをトップにする**
- 分かることは向きで違う。前傾は後方だけ、腰の横移動は正面だけ
- 右上の共有ボタンで、動画と結果を書き出せる
- 標準カメラのスローモーションは、はじめの画面の **写真ライブラリの動画を解析する** から

## 5. 開発

```bash
cd app
flutter pub get
flutter analyze
flutter test
python ../.specify/scripts/check/trace.py --write
```

画面の見た目を画像にするには `app/tool/screenshots.dart` の先頭を参照。
