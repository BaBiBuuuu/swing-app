// DD-003-051 約束ごとの検査（NFR-003-010, NFR-003-011, FR-003-053）
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<File> _files(String dir, String ext) =>
    Directory(dir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith(ext));

void main() {
  test('依存の向き: core は画面・端末・ファイルを知らず、data は画面・端末を知らない', () {
    const banned = {
      'lib/core': [
        'package:flutter',
        'material_ui',
        'dart:io',
        '/data/',
        '/platform/',
        '/app/',
        '/ui/',
      ],
      'lib/data': [
        'package:flutter',
        'material_ui',
        '/platform/',
        '/app/',
        '/ui/',
      ],
      'lib/platform': ['/app/', '/ui/'],
      'lib/app': ['/ui/', 'material_ui'],
    };
    banned.forEach((dir, words) {
      for (final f in _files(dir, '.dart')) {
        for (final line in f.readAsLinesSync().where(
          (l) => l.startsWith('import'),
        )) {
          for (final w in words) {
            expect(line.contains(w), isFalse, reason: '${f.path}: $line');
          }
        }
      }
    });
  });

  test('外部と通信する部品・API を使っていない', () {
    final words = RegExp(
      r'HttpClient|WebSocket|package:http/|Socket\.|VideoPlayerController\.network|'
      r'URLSession|NWConnection|URLRequest|CFNetwork|WKWebView',
    );
    for (final f in [
      ..._files('lib', '.dart'),
      ..._files('ios/Runner', '.swift'),
    ]) {
      expect(words.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  test('許可はカメラだけ。Bluetooth・マイク・写真の許可を求めない', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final asked = RegExp(r'<key>(NS\w+UsageDescription)</key>')
        .allMatches(plist)
        .map((m) => m[1])
        .toSet();
    expect(asked, {'NSCameraUsageDescription'});
    for (final f in _files('ios/Runner', '.swift')) {
      expect(f.readAsStringSync().contains('import CoreBluetooth'), isFalse);
    }
  });

  test('Swift のファイルがすべて Xcode の設定に入っている', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    for (final f in _files('ios/Runner', '.swift')) {
      final name = f.uri.pathSegments.last;
      expect(project, contains('/* $name in Sources */ = {'), reason: name);
      expect(
        RegExp(
          '^\\s+\\w{24} /\\* ${RegExp.escape(name)} in Sources \\*/,',
          multiLine: true,
        ).hasMatch(project),
        isTrue,
        reason: name,
      );
    }
    expect(project.contains('IPHONEOS_DEPLOYMENT_TARGET = 17.0;'), isTrue);
    expect(project.contains('IPHONEOS_DEPLOYMENT_TARGET = 15.0;'), isFalse);
  });

  test('Dart と Swift で、受け口の名前と失敗の符号が一致する', () {
    final swift = _files(
      'ios/Runner',
      '.swift',
    ).map((f) => f.readAsStringSync()).join('\n');
    for (final name in [
      'swing_app/device', 'swing_app/progress',
      'documentsPath', 'freeBytes', 'capture', 'pickVideo', 'analyze',
      'cancelAnalyze', 'share',
      'outputPath', 'videoPath', 'seconds', 'countdown', 'maxFps', 'paths',
      'camera_denied',
      'no_camera',
      'low_space',
      'interrupted',
      'bad_video',
      'cancelled',
      'swing.pose', //
    ]) {
      expect(swift, contains('"$name"'), reason: name);
    }
  });
}
