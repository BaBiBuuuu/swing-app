// DD-003-031 収録の置き場所 / DD-003-032 壊れた記録（FR-003-040, FR-003-041, NFR-003-002, NFR-003-003）
import 'dart:io';

import '../core/pose/pose_series.dart';
import 'json_file.dart';
import 'recording.dart';

/// 一覧の 1 件。
sealed class StoredItem {
  String get id;
}

class StoredRecording extends StoredItem {
  StoredRecording(this.recording, this.analysis, this.analysisError);
  final Recording recording;

  /// まだ解析していなければ null。
  final SavedAnalysis? analysis;

  /// 解析の記録が読めないときの理由。
  final String? analysisError;

  @override
  String get id => recording.id;
}

class UnreadableRecording extends StoredItem {
  UnreadableRecording(this.id, this.reason);
  @override
  final String id;
  final String reason;
}

class RecordingStore {
  RecordingStore(Directory documents)
    : root = Directory('${documents.path}/recordings');

  final Directory root;

  Directory folder(String id) {
    if (!RegExp(r'^[0-9A-Za-z_-]+$').hasMatch(id)) {
      throw ArgumentError.value(id, 'id', '収録の ID が正しくありません');
    }
    return Directory('${root.path}/$id');
  }

  File _file(String id, String name) => File('${folder(id).path}/$name');
  File videoFile(Recording r) => _file(r.id, r.videoFile);
  File poseFile(String id) => _file(id, 'pose.json');
  File analysisFile(String id) => _file(id, 'analysis.json');
  File recordingFile(String id) => _file(id, 'recording.json');

  /// 撮影・取り込み用の仮のフォルダ。
  Future<Directory> beginNew() async {
    await root.create(recursive: true);
    return root.createTemp('.new-');
  }

  /// 仮のフォルダを収録にする。動画が入っていなければ失敗する。
  Future<Recording> commitNew(Directory temp, Recording r) async {
    final video = File('${temp.path}/${r.videoFile}');
    if (!video.existsSync() || video.lengthSync() == 0) {
      throw const FormatException('動画が保存されていません');
    }
    final target = folder(r.id);
    if (target.existsSync()) throw StateError('同じ ID の収録があります: ${r.id}');
    await writeJsonSafely(
      File('${temp.path}/recording.json'),
      r.json,
      Recording.fromJson,
    );
    await temp.rename(target.path);
    return r;
  }

  /// 撮影をやめたとき。動画が残っていれば消さない。
  Future<void> abandonNew(Directory temp) async {
    if (!temp.existsSync()) return;
    final hasVideo = temp.listSync().whereType<File>().any(
      (f) => f.lengthSync() > 0,
    );
    if (!hasVideo) await temp.delete(recursive: true);
  }

  /// 新しい順。1 件読めなくても、ほかは返す。
  Future<List<StoredItem>> list() async {
    if (!root.existsSync()) return [];
    final out = <StoredItem>[];
    for (final d in root.listSync().whereType<Directory>()) {
      final id = d.path.replaceAll(r'\', '/').split('/').last;
      if (id.startsWith('.')) continue;
      out.add(await load(id));
    }
    out.sort((a, b) => b.id.compareTo(a.id));
    return out;
  }

  Future<StoredItem> load(String id) async {
    final Recording r;
    try {
      r = Recording.fromJson(await readJson(recordingFile(id)));
      if (r.id != id) throw const FormatException('フォルダの名前と ID が違います');
      if (!videoFile(r).existsSync()) throw const FormatException('動画がありません');
    } on FormatException catch (e) {
      return UnreadableRecording(id, e.message);
    } on ArgumentError {
      return UnreadableRecording(id, 'フォルダの名前が正しくありません');
    }
    if (!analysisFile(id).existsSync()) return StoredRecording(r, null, null);
    try {
      final a = SavedAnalysis.fromJson(await readJson(analysisFile(id)));
      return StoredRecording(r, a, null);
    } on FormatException catch (e) {
      return StoredRecording(r, null, e.message);
    }
  }

  Future<PoseSeries> loadPose(String id) async =>
      PoseSeries.fromJson(await readJson(poseFile(id)));

  Future<void> saveAnalysis(String id, SavedAnalysis a) =>
      writeJsonSafely(analysisFile(id), a.toJson(), SavedAnalysis.fromJson);

  /// 読めない解析の記録を、別の名前で残す。
  Future<void> keepUnreadableAnalysis(String id) async {
    var n = 1;
    while (_file(id, 'analysis.unreadable-$n.json').existsSync()) {
      n++;
    }
    await analysisFile(id).copy(_file(id, 'analysis.unreadable-$n.json').path);
  }

  /// 収録を消す。画面の確認のあとにだけ呼ぶ。
  Future<void> delete(String id) => folder(id).delete(recursive: true);

  /// 同じ撮影方向で、1 つ前に解析が済んだ収録。
  Future<SavedAnalysis?> previousOf(Recording r) async {
    for (final item in await list()) {
      if (item is StoredRecording &&
          item.id.compareTo(r.id) < 0 &&
          item.recording.view == r.view &&
          item.analysis != null &&
          item.analysis!.swings.isNotEmpty) {
        return item.analysis;
      }
    }
    return null;
  }

  static String newId(DateTime t) {
    String p(int v, [int w = 2]) => v.toString().padLeft(w, '0');
    return '${p(t.year, 4)}${p(t.month)}${p(t.day)}-'
        '${p(t.hour)}${p(t.minute)}${p(t.second)}-${p(t.millisecond, 3)}';
  }
}
