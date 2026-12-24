// DD-003-030 検証してから置き換える（NFR-003-001）
import 'dart:convert';
import 'dart:io';

/// 書く前に検証し、別名で書き終えて読み直してから置き換える。
/// どこで失敗しても、前からあるファイルは残る。
Future<void> writeJsonSafely(
  File file,
  Map<String, Object?> json,
  void Function(Object? json) validate,
) async {
  final text = jsonEncode(json);
  validate(jsonDecode(text));
  final tmp = File('${file.path}.tmp');
  await tmp.writeAsString(text, flush: true);
  validate(jsonDecode(await tmp.readAsString()));
  await tmp.rename(file.path);
}

/// 読めないときは [FormatException] にそろえる。
Future<Object?> readJson(File file) async {
  final String text;
  try {
    text = await file.readAsString();
  } on FileSystemException catch (e) {
    if (e.osError != null && !file.existsSync()) {
      throw FormatException('${file.uri.pathSegments.last} がありません');
    }
    throw FormatException('${file.uri.pathSegments.last} を読めません');
  }
  try {
    return jsonDecode(text);
  } on FormatException {
    throw FormatException('${file.uri.pathSegments.last} が壊れています');
  }
}

/// 種類と版を確かめる。新しすぎる版は開かない。
Map<String, Object?> checkHeader(Object? json, String format, int version) {
  if (json is! Map<String, Object?>) {
    throw const FormatException('記録の形が違います');
  }
  if (json['format'] != format) {
    throw FormatException('種類が違います（${json['format']}）');
  }
  final v = json['version'];
  if (v is! int || v < 1) throw const FormatException('版が読めません');
  if (v > version) {
    throw FormatException('このアプリより新しい版（$v）で作られています。アプリを新しくしてください');
  }
  return json;
}
