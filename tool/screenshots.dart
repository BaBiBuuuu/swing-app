// 画面の見た目を画像にする（手元の確認用。自動テストには含めない）。
//   flutter test --no-pub tool/screenshots.dart --dart-define=OUT=<書き出し先> --dart-define=FONT=<日本語フォント>
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swing_app/app/analysis_service.dart';
import 'package:swing_app/data/recording_store.dart';
import 'package:swing_app/data/settings.dart';
import 'package:swing_app/ui/app.dart';

import '../test/support/helpers.dart';

const _out = String.fromEnvironment('OUT');
const _font = String.fromEnvironment('FONT');

void main() {
  testWidgets('画面', (t) async {
    await t.runAsync(() async {
      final font = ByteData.sublistView(File(_font).readAsBytesSync());
      for (final f in [
        'Roboto',
        'CupertinoSystemText',
        'CupertinoSystemDisplay',
        '.SF UI Text',
        '.SF UI Display',
      ]) {
        await (FontLoader(f)..addFont(Future.value(font))).load();
      }
      final icons = File(
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(icons.readAsBytesSync())),
          ))
          .load();
    });
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    final dir = Directory.systemTemp.createTempSync('swing');
    final device = FakeDevice(dir, pose: 'behind1004');
    final services = Services(
      AnalysisService(device, RecordingStore(dir)),
      SettingsStore(dir),
    );
    final root = GlobalKey();
    var n = 0;
    Future<void> shot(String name) async {
      await t.pump(const Duration(seconds: 1));
      await t.runAsync(() async {
        final b =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await b.toImage(pixelRatio: 1);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/${n++}_$name.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    Future<void> until(Finder f) async {
      for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await t.pump(const Duration(milliseconds: 300));
      }
      expect(f, findsWidgets);
    }

    await t.pumpWidget(RepaintBoundary(key: root, child: SwingApp(services)));
    await until(find.textContaining('まだ記録がありません'));
    await shot('home');
    await t.tap(find.text('撮影する'));
    await until(find.text('身長（cm）'));
    await shot('settings');
    await t.enterText(find.byType(TextField), '178');
    await t.tap(find.text('保存する'));
    await until(find.text('カメラを開く'));
    await shot('setup');
    await t.tap(find.text('後方').first);
    await t.pump();
    await t.tap(find.text('カメラを開く'));
    await until(find.text('動画で見る'));
    await shot('result');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -650));
    await shot('result2');
    await t.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await shot('result3');
    await t.drag(find.byType(Scrollable).first, const Offset(0, 9000));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('動画で見る'));
    await until(find.text('4 回目'));
    await t.tap(find.text('トップ'));
    await t.pump();
    await shot('player');
    await t.pageBack();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.pageBack();
    await until(find.byTooltip('削除'));
    await shot('history');
  });
}
