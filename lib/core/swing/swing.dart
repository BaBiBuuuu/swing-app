// DD-003-013 素振りと局面の手直し（FR-003-021, NFR-003-004）

/// 撮影方向。後方は、右打ちの右手側（飛球線の後ろ）から撮る向き。
enum CameraView {
  front('正面'),
  behind('後方');

  const CameraView(this.label);
  final String label;
}

enum Phase {
  address('アドレス'),
  top('トップ'),
  impact('インパクト'),
  finish('フィニッシュ');

  const Phase(this.label);
  final String label;
}

class Swing {
  const Swing(this.auto, [this.manual = const {}, this.topHoldSeconds = 0]);

  /// 自動で求めた時刻。未検出は入れない。
  final Map<Phase, double> auto;

  /// 利用者が直した時刻。直した局面だけ。
  final Map<Phase, double> manual;

  /// トップで止めていた時間。
  final double topHoldSeconds;

  /// 使う時刻（手直しを優先）。
  double? operator [](Phase p) => manual[p] ?? auto[p];

  bool isManual(Phase p) => manual.containsKey(p);

  /// 局面を直す。並びが崩れるなら理由の文を投げる。
  Swing withManual(Phase p, double t) {
    final next = Swing(auto, {...manual, p: t}, topHoldSeconds);
    for (final other in Phase.values) {
      final o = next[other];
      if (other == p || o == null) continue;
      if (other.index < p.index && o >= t) {
        throw PhaseOrderException('${p.label}は${other.label}より後にしてください');
      }
      if (other.index > p.index && o <= t) {
        throw PhaseOrderException('${p.label}は${other.label}より前にしてください');
      }
    }
    return next;
  }

  Swing withoutManual() => Swing(auto, const {}, topHoldSeconds);

  double get start => this[Phase.address] ?? (this[Phase.top] ?? 0) - 1;
  double get end => this[Phase.finish] ?? (this[Phase.impact] ?? start) + 1;

  Map<String, Object?> toJson() => {
    'auto': {for (final p in Phase.values) p.name: auto[p]},
    'manual': {for (final e in manual.entries) e.key.name: e.value},
    'topHoldSeconds': topHoldSeconds,
  };

  factory Swing.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('素振りの記録の形が違います');
    Map<Phase, double> read(Object? m) {
      if (m is! Map) throw const FormatException('局面の記録の形が違います');
      return {
        for (final p in Phase.values)
          if (m[p.name] case final num v) p: v.toDouble(),
      };
    }

    final hold = json['topHoldSeconds'];
    return Swing(
      read(json['auto']),
      read(json['manual'] ?? const {}),
      hold is num ? hold.toDouble() : 0,
    );
  }
}

class PhaseOrderException implements Exception {
  const PhaseOrderException(this.message);
  final String message;
  @override
  String toString() => message;
}
