// DD-003-030, DD-003-031, DD-003-032, DD-003-034
// （FR-003-040, FR-003-041, FR-003-044, NFR-003-001〜003）
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swing_app/core/swing/swing.dart';
import 'package:swing_app/data/json_file.dart';
import 'package:swing_app/data/recording.dart';
import 'package:swing_app/data/recording_store.dart';
import 'package:swing_app/data/settings.dart';

const _video = VideoInfo(width: 1080, height: 1920, fps: 120, durationSec: 10);

Recording _rec(String id, [CameraView view = CameraView.front]) =>
    Recording.create(
      id: id,
      createdAt: DateTime(2026, 12, 24),
      view: view,
      source: 'camera',
      video: _video,
      heightCm: 178,
    );

void main() {
  late Directory dir;
  late RecordingStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('swing');
    store = RecordingStore(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> add(
    String id, {
    bool analyzed = false,
    CameraView view = CameraView.front,
  }) async {
    final t = await store.beginNew();
    File('${t.path}/video.mov').writeAsBytesSync([1]);
    await store.commitNew(t, _rec(id, view));
    if (analyzed) {
      await store.saveAnalysis(
        id,
        SavedAnalysis(
          swings: const [
            Swing({Phase.top: 1}),
          ],
          topIssue: null,
          metrics: {'tempo': double.parse(id)},
        ),
      );
    }
  }

  test('検証に落ちた内容は書かず、前の内容を残す', () async {
    final f = File('${dir.path}/a.json');
    void check(Object? j) => checkHeader(j, 'x', 1);
    await writeJsonSafely(f, {'format': 'x', 'version': 1, 'n': 1}, check);
    final before = f.readAsStringSync();
    await expectLater(
      writeJsonSafely(f, {'format': 'y', 'version': 1}, check),
      throwsFormatException,
    );
    expect(f.readAsStringSync(), before);
    expect(File('${f.path}.tmp').existsSync(), isFalse);
  });

  test('作った収録を新しい順に返し、削除したものだけが消える', () async {
    await add('1');
    await add('2');
    expect([for (final i in await store.list()) i.id], ['2', '1']);
    await store.delete('1');
    expect([for (final i in await store.list()) i.id], ['2']);
  });

  test('同じ ID には書かない。動画の無い収録は作らない', () async {
    await add('1');
    await expectLater(add('1'), throwsStateError);
    final t = await store.beginNew();
    await expectLater(store.commitNew(t, _rec('9')), throwsFormatException);
  });

  test('撮影をやめた仮のフォルダは、動画があれば消さず、一覧にも出さない', () async {
    final empty = await store.beginNew();
    await store.abandonNew(empty);
    expect(empty.existsSync(), isFalse);
    final kept = await store.beginNew();
    File('${kept.path}/video.mov').writeAsBytesSync([1]);
    await store.abandonNew(kept);
    expect(kept.existsSync(), isTrue);
    expect(await store.list(), isEmpty);
  });

  test('壊れた・新しい版・動画の無い収録は理由つきで返し、ほかは読める。ファイルは変えない', () async {
    for (final id in ['1', '2', '3', '4']) {
      await add(id);
    }
    final broken = store.recordingFile('1')..writeAsStringSync('{');
    final newer = store.recordingFile('2');
    newer.writeAsStringSync(
      newer.readAsStringSync().replaceFirst('"version":1', '"version":99'),
    );
    final newerText = newer.readAsStringSync();
    File('${store.folder('3').path}/video.mov').deleteSync();
    final items = {for (final i in await store.list()) i.id: i};
    expect((items['1']! as UnreadableRecording).reason, contains('壊れ'));
    expect((items['2']! as UnreadableRecording).reason, contains('新しい版'));
    expect((items['3']! as UnreadableRecording).reason, contains('動画'));
    expect(items['4'], isA<StoredRecording>());
    expect(broken.readAsStringSync(), '{');
    expect(newer.readAsStringSync(), newerText);
  });

  test('1 つ前の収録は、同じ撮影方向で解析済みのもの', () async {
    await add('1', analyzed: true);
    await add('2', analyzed: true, view: CameraView.behind);
    await add('3');
    await add('4', analyzed: true);
    expect((await store.previousOf(_rec('4')))!.metrics['tempo'], 1);
    expect(await store.previousOf(_rec('1')), isNull);
  });

  test('ID に使えない文字は受け付けない', () {
    expect(() => store.folder('../x'), throwsArgumentError);
  });

  group('設定', () {
    test('保存して読める', () async {
      final s = SettingsStore(dir);
      expect((await s.load()).heightCm, isNull);
      await s.save(const AppSettings(heightCm: 178, recordSeconds: 30));
      final r = await s.load();
      expect((r.heightCm, r.recordSeconds, r.countdownSeconds), (178, 30, 10));
      expect(s.problem, isNull);
    });

    test('壊れていたら、写しを残し、理由を示してはじめの値で動く', () async {
      final s = SettingsStore(dir);
      s.file.writeAsStringSync('こわれた');
      expect((await s.load()).heightCm, isNull);
      expect(s.problem, isNotNull);
      expect(
        File('${dir.path}/settings.broken.json').readAsStringSync(),
        'こわれた',
      );
    });

    test('範囲の外の値は書かない', () {
      expect(
        SettingsStore(dir).save(const AppSettings(heightCm: 20)),
        throwsFormatException,
      );
    });
  });
}
