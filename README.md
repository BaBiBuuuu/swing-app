# スイング解析

iPhone 1 台でゴルフの素振りを撮影し、フォームの直すところを示すアプリです。
撮影も解析も iPhone の中だけで行い、動画を外部へ送りません。iOS 17 以降が対象です。

## ipa

push すると GitHub Actions が未署名の ipa を作り、Releases に置きます。
AltStore などで自分の Apple ID により署名して入れてください。

## 文書

要求・設計・検証の記録は `specs/003-iphone-swing-app/` にあります。元のリポジトリで書いているため、
文書中の `app/` はこのリポジトリの最上位を指し、`.specify/` や `scripts/` などここに無いものも出てきます。

## テスト

実際の素振りの記録は個人のデータなので、このリポジトリには含みません。記録を使わないテストだけを実行します。

```bash
flutter test --exclude-tags recorded
```
