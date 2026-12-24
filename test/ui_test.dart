// DD-003-040, DD-003-041, DD-003-042, DD-003-043, DD-003-044
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swing_app/app/analysis_service.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/data/recording_store.dart';
import 'package:swing_app/data/settings.dart';
import 'package:swing_app/platform/device_gateway.dart';
import 'package:swing_app/ui/app.dart';

import 'support/helpers.dart';

void main() {
  late Directory dir;
  late FakeDevice device;
  late Services services;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('swing');
    device = FakeDevice(dir);
    services = Services(
      AnalysisService(device, RecordingStore(dir)),
      SettingsStore(dir),
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// ファイルと別の isolate の処理を進める。
  Future<void> settle(WidgetTester t, Finder until) async {
    for (var i = 0; i < 100; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 300));
      if (until.evaluate().isNotEmpty) return;
    }
    fail('出てこない: $until');
  }

  Future<void> start(WidgetTester t, {bool height = true}) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    if (height) {
      await t.runAsync(
        () => services.settings.save(const AppSettings(heightCm: 178)),
      );
    }
    await t.pumpWidget(SwingApp(services));
  }

  Future<void> shoot(WidgetTester t, CameraView view) async {
    await settle(t, find.textContaining('まだ記録がありません'));
    await t.tap(find.text('撮影する'));
    await settle(t, find.text('カメラを開く'));
    await t.tap(find.text(view.label).first);
    await t.pump();
    await t.tap(find.text('カメラを開く'));
    await settle(t, find.text('動画で見る'));
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('身長が未入力なら、撮影の前に聞く', (t) async {
    await start(t, height: false);
    await settle(t, find.textContaining('まだ記録がありません'));
    await t.tap(find.text('撮影する'));
    await settle(t, find.text('身長（cm）'));
    await t.enterText(find.byType(TextField), '20');
    await t.tap(find.text('保存する'));
    await t.pump();
    expect(find.textContaining('100〜230'), findsOneWidget);
    await t.enterText(find.byType(TextField), '178');
    await t.tap(find.text('保存する'));
    await settle(t, find.text('カメラを開く'));
  });

  testWidgets('後方で撮ると、操作なしで結果まで進み、最優先が先頭に出る', tags: 'recorded', (t) async {
    device.pose = 'behind1004';
    await start(t);
    await shoot(t, CameraView.behind);
    expect(find.textContaining('まずはこれを直す'), findsOneWidget);
    expect(find.textContaining('起き上がって'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('測れなかったもの'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await t.pump();
    expect(find.textContaining('参考値'), findsWidgets);
    await t.scrollUntilVisible(
      find.text('骨格推定の品質'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byTooltip('書き出す'));
    await t.pump();
    expect(device.shared, hasLength(3));
  });

  testWidgets('動画の画面で局面へ移り、直して、戻せる', tags: 'recorded', (t) async {
    await start(t);
    await shoot(t, CameraView.front);
    await t.tap(find.text('動画で見る'));
    await settle(t, find.text('4 回目'));
    await t.tap(find.text('トップ'));
    await t.pump();
    await t.pump();
    expect(find.text('8.13 秒'), findsOneWidget);
    await t.tap(find.byTooltip('1 コマ戻る'));
    await t.pump();
    await t.pump();
    await t.tap(find.textContaining('位置がずれているとき'));
    await t.pumpAndSettle();
    await t.tap(find.text('ここをトップにする'));
    await settle(t, find.textContaining('手直し'));
    await t.tap(find.text('自動に戻す'));
    for (var i = 0; i < 60 && find.text('自動に戻す').evaluate().isNotEmpty; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('自動に戻す'), findsNothing);
  });

  testWidgets('履歴に出て、確認で「やめる」なら消えず、「削除する」で消える', tags: 'recorded', (t) async {
    await start(t);
    await shoot(t, CameraView.front);
    await t.pageBack();
    await settle(t, find.byTooltip('削除'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byTooltip('削除'));
    await t.pumpAndSettle();
    await t.tap(find.text('やめる'));
    await t.pumpAndSettle();
    expect(find.textContaining('素振り 4 回'), findsOneWidget);
    await t.tap(find.byTooltip('削除'));
    await t.pumpAndSettle();
    await t.tap(find.text('削除する'));
    await settle(t, find.textContaining('まだ記録がありません'));
  });

  testWidgets('カメラの許可が無いと、直し方を示す', (t) async {
    device.captureError = DeviceFailure.fromCode('camera_denied');
    await start(t);
    await settle(t, find.textContaining('まだ記録がありません'));
    await t.tap(find.text('撮影する'));
    await settle(t, find.text('カメラを開く'));
    await t.tap(find.text('カメラを開く'));
    await settle(t, find.textContaining('「カメラ」をオン'));
  });
}
