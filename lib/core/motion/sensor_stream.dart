// DD-003-033, DD-003-050 センサの記録と共通の時計（FR-003-050, FR-003-051）

/// センサの時刻を、映像の先頭を 0 秒とする時刻に直す。
/// 映像の時刻 = センサの時刻 × rate + offsetSec
class SensorClock {
  const SensorClock({this.offsetSec = 0, this.rate = 1});

  final double offsetSec;
  final double rate;

  double toVideo(double sensorTime) => sensorTime * rate + offsetSec;
  double toSensor(double videoTime) => (videoTime - offsetSec) / rate;

  Map<String, Object?> toJson() => {'offsetSec': offsetSec, 'rate': rate};

  factory SensorClock.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('センサの時計の形が違います');
    final o = json['offsetSec'];
    final r = json['rate'];
    if (o is! num || r is! num || !o.isFinite || !r.isFinite || r <= 0) {
      throw const FormatException('センサの時計の値が正しくありません');
    }
    return SensorClock(offsetSec: o.toDouble(), rate: r.toDouble());
  }
}

/// センサ 1 個の、1 回の収録分の記録。種類を限らない（9 軸なら kind は imu9）。
class SensorStream {
  const SensorStream({
    required this.kind,
    required this.mount,
    required this.clock,
    required this.channels,
    required this.samples,
  });

  static const format = 'swing.sensor';
  static const version = 1;

  final String kind;
  final String mount;
  final SensorClock clock;

  /// 列の名前と単位（例 `ax:m/s2`）。
  final List<String> channels;

  /// 1 行 = [センサの時刻, 値, …]。
  final List<List<double>> samples;

  Map<String, Object?> toJson() => {
    'format': format,
    'version': version,
    'kind': kind,
    'mount': mount,
    'clock': clock.toJson(),
    'channels': channels,
    'samples': samples,
  };

  factory SensorStream.fromJson(Object? json) {
    if (json is! Map || json['format'] != format) {
      throw const FormatException('センサの記録ではありません');
    }
    final v = json['version'];
    if (v is! int || v < 1 || v > version) {
      throw FormatException('センサの記録の版が読めません: $v');
    }
    final channels = json['channels'];
    final samples = json['samples'];
    if (channels is! List || samples is! List) {
      throw const FormatException('センサの記録に channels か samples がありません');
    }
    var last = double.negativeInfinity;
    final rows = <List<double>>[];
    for (final row in samples) {
      if (row is! List ||
          row.length != channels.length + 1 ||
          row.any((e) => e is! num || !e.isFinite)) {
        throw const FormatException('センサの記録の列の数か値が正しくありません');
      }
      final r = [for (final e in row) (e as num).toDouble()];
      if (r.first <= last) throw const FormatException('センサの時刻が前後しています');
      last = r.first;
      rows.add(r);
    }
    return SensorStream(
      kind: '${json['kind']}',
      mount: '${json['mount']}',
      clock: SensorClock.fromJson(json['clock']),
      channels: [for (final c in channels) '$c'],
      samples: rows,
    );
  }
}
