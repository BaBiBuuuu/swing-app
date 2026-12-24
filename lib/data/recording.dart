// DD-003-031 収録 / DD-003-033 センサの記録を失わない（FR-003-050, FR-003-052）
import '../core/swing/swing.dart';
import 'json_file.dart';

class VideoInfo {
  const VideoInfo({
    required this.width,
    required this.height,
    required this.fps,
    required this.durationSec,
  });

  final int width;
  final int height;
  final double fps;
  final double durationSec;

  factory VideoInfo.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('動画の情報がありません');
    double n(String k) {
      final v = json[k];
      if (v is num && v.isFinite && v > 0) return v.toDouble();
      throw FormatException('動画の $k が正しくありません');
    }

    return VideoInfo(
      width: n('width').round(),
      height: n('height').round(),
      fps: n('fps'),
      durationSec: n('durationSec'),
    );
  }

  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'fps': fps,
    'durationSec': durationSec,
  };
}

/// recording.json。元の内容（知らない項目・センサの記録）をそのまま持つ。
class Recording {
  Recording._(
    this.json,
    this.id,
    this.createdAt,
    this.view,
    this.video,
    this.videoFile,
    this.heightCm,
  );

  static const format = 'swing.recording';
  static const version = 1;

  final Map<String, Object?> json;
  final String id;
  final DateTime createdAt;
  final CameraView view;
  final VideoInfo video;
  final String videoFile;
  final double heightCm;

  /// センサの記録への参照。知らない種類も含む。
  List<Object?> get sensors => (json['sensors'] as List?) ?? const [];

  factory Recording.create({
    required String id,
    required DateTime createdAt,
    required CameraView view,
    required String source,
    required VideoInfo video,
    required double heightCm,
    String videoFile = 'video.mov',
  }) => Recording.fromJson({
    'format': format,
    'version': version,
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'view': view.name,
    'source': source,
    'video': {'file': videoFile, ...video.toJson()},
    'heightCm': heightCm,
    'sensors': <Object?>[],
  });

  factory Recording.fromJson(Object? raw) {
    final json = checkHeader(raw, format, version);
    final id = json['id'];
    final at = json['createdAt'];
    final view = CameraView.values.asNameMap()[json['view']];
    final height = json['heightCm'];
    final video = json['video'];
    final date = at is String ? DateTime.tryParse(at) : null;
    if (id is! String || id.isEmpty) throw const FormatException('ID がありません');
    if (date == null) throw const FormatException('日時が読めません');
    if (view == null) throw const FormatException('撮影方向が読めません');
    if (height is! num) throw const FormatException('身長が読めません');
    final file = video is Map ? video['file'] : null;
    if (file is! String || file.contains('/') || file.contains(r'\')) {
      throw const FormatException('動画のファイル名が正しくありません');
    }
    if (json['sensors'] != null && json['sensors'] is! List) {
      throw const FormatException('センサの記録の形が違います');
    }
    return Recording._(
      json,
      id,
      date,
      view,
      VideoInfo.fromJson(video),
      file,
      height.toDouble(),
    );
  }
}

/// analysis.json。
class SavedAnalysis {
  const SavedAnalysis({
    required this.swings,
    required this.topIssue,
    required this.metrics,
    this.extra = const {},
  });

  static const format = 'swing.analysis';
  static const version = 1;

  final List<Swing> swings;

  /// 最優先で直すところの名前（一覧に出す控え）。
  final String? topIssue;

  /// 指標の名前 → 測れた素振りの中央値（前回との比較用の控え）。
  final Map<String, double> metrics;

  /// 知らない項目。書き直すときに残す。
  final Map<String, Object?> extra;

  Map<String, Object?> toJson() => {
    ...extra,
    'format': format,
    'version': version,
    'swings': [for (final s in swings) s.toJson()],
    'summary': {'swingCount': swings.length, 'topIssue': topIssue},
    'metrics': metrics,
  };

  factory SavedAnalysis.fromJson(Object? raw) {
    final json = checkHeader(raw, format, version);
    final swings = json['swings'];
    final summary = json['summary'];
    final metrics = json['metrics'];
    if (swings is! List || metrics is! Map) {
      throw const FormatException('解析の記録の形が違います');
    }
    return SavedAnalysis(
      swings: [for (final s in swings) Swing.fromJson(s)],
      topIssue: summary is Map ? summary['topIssue'] as String? : null,
      metrics: {
        for (final e in metrics.entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble(),
      },
      extra: {
        for (final e in json.entries)
          if (!const {
            'format',
            'version',
            'swings',
            'summary',
            'metrics',
          }.contains(e.key))
            e.key: e.value,
      },
    );
  }
}
