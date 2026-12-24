// DD-003-034 設定（FR-003-044）
import 'dart:io';

import 'json_file.dart';

class AppSettings {
  const AppSettings({
    this.heightCm,
    this.recordSeconds = 20,
    this.countdownSeconds = 10,
  });

  static const format = 'swing.settings';
  static const version = 1;
  static const recordChoices = [10, 20, 30];
  static const countdownChoices = [5, 10, 15];
  static const minHeight = 100.0;
  static const maxHeight = 230.0;

  /// 未入力なら null。
  final double? heightCm;
  final int recordSeconds;
  final int countdownSeconds;

  AppSettings copyWith({
    double? heightCm,
    int? recordSeconds,
    int? countdownSeconds,
  }) => AppSettings(
    heightCm: heightCm ?? this.heightCm,
    recordSeconds: recordSeconds ?? this.recordSeconds,
    countdownSeconds: countdownSeconds ?? this.countdownSeconds,
  );

  Map<String, Object?> toJson() => {
    'format': format,
    'version': version,
    'heightCm': heightCm,
    'recordSeconds': recordSeconds,
    'countdownSeconds': countdownSeconds,
  };

  factory AppSettings.fromJson(Object? raw) {
    final json = checkHeader(raw, format, version);
    final h = json['heightCm'];
    if (h != null && (h is! num || h < minHeight || h > maxHeight)) {
      throw const FormatException('身長の値が正しくありません');
    }
    int pick(String k, List<int> choices) {
      final v = json[k];
      if (v is int && choices.contains(v)) return v;
      throw FormatException('$k の値が正しくありません');
    }

    return AppSettings(
      heightCm: (h as num?)?.toDouble(),
      recordSeconds: pick('recordSeconds', recordChoices),
      countdownSeconds: pick('countdownSeconds', countdownChoices),
    );
  }
}

class SettingsStore {
  SettingsStore(Directory documents)
    : file = File('${documents.path}/settings.json');

  final File file;

  /// 壊れているときの理由。画面で知らせる。
  String? problem;

  Future<AppSettings> load() async {
    problem = null;
    if (!file.existsSync()) return const AppSettings();
    try {
      return AppSettings.fromJson(await readJson(file));
    } on FormatException catch (e) {
      final keep = File('${file.parent.path}/settings.broken.json');
      await file.copy(keep.path);
      problem = '設定を読めなかったため、はじめの値に戻しました（${e.message}）。';
      return const AppSettings();
    }
  }

  Future<void> save(AppSettings s) =>
      writeJsonSafely(file, s.toJson(), AppSettings.fromJson);
}
