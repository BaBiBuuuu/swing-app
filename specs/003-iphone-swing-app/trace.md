# 対応表（自動生成）: iPhone 1 台でのスイング解析（ver2）

`python .specify/scripts/check/trace.py --write` が作る。手で編集しない。

## 1. 要求 → アーキテクチャ → 詳細設計 → コード → 検証

| 要求 | 構成要素 | 詳細設計 | コード | 検証 | タスク |
|---|---|---|---|---|---|
| FR-003-001 | ARC-003-004 | DD-003-022 | `ios/Runner/CaptureViewController.swift` | VER-003-101<br>VER-003-103 | T-003-020 |
| FR-003-002 | ARC-003-001<br>ARC-003-009 | DD-003-021<br>DD-003-041 | `lib/app/analysis_service.dart`<br>`lib/ui/setup_page.dart` | VER-003-011<br>VER-003-015<br>VER-003-101 | T-003-015 |
| FR-003-003 | ARC-003-004 | DD-003-022 | `ios/Runner/CaptureViewController.swift` | VER-003-101<br>VER-003-103 | T-003-020 |
| FR-003-004 | ARC-003-004 | DD-003-022 | `ios/Runner/CaptureViewController.swift` | VER-003-102 | T-003-020<br>T-003-033 |
| FR-003-005 | ARC-003-003<br>ARC-003-002 | DD-003-020<br>DD-003-021<br>DD-003-024 | `ios/Runner/AppDelegate.swift`<br>`ios/Runner/SceneDelegate.swift`<br>`ios/Runner/SwingDevicePlugin.swift`<br>`lib/app/analysis_service.dart`<br>`lib/platform/device_gateway.dart` | VER-003-011<br>VER-003-013<br>VER-003-106 | T-003-022<br>T-003-050 |
| FR-003-006 | ARC-003-001 | DD-003-041 | `lib/ui/setup_page.dart` | VER-003-015<br>VER-003-101 | T-003-016 |
| FR-003-010 | ARC-003-005 | DD-003-001<br>DD-003-023 | `ios/Runner/PoseAnalyzer.swift`<br>`lib/core/pose/pose_series.dart` | VER-003-001<br>VER-003-104 | T-003-002<br>T-003-021 |
| FR-003-011 | ARC-003-005 | DD-003-023 | `ios/Runner/PoseAnalyzer.swift` | VER-003-104 | T-003-021 |
| FR-003-012 | ARC-003-006 | DD-003-002 | `lib/core/pose/swap_fixer.dart` | VER-003-002<br>VER-003-005<br>VER-003-104 | T-003-010 |
| FR-003-013 | ARC-003-006 | DD-003-001<br>DD-003-003<br>DD-003-043 | `lib/core/pose/pose_cleaner.dart`<br>`lib/core/pose/pose_series.dart`<br>`lib/ui/player_page.dart`<br>`lib/ui/skeleton_painter.dart` | VER-003-001<br>VER-003-003<br>VER-003-112 | T-003-011 |
| FR-003-014 | ARC-003-005<br>ARC-003-008 | DD-003-001<br>DD-003-018<br>DD-003-023 | `ios/Runner/PoseAnalyzer.swift`<br>`lib/core/advice/rotation.dart`<br>`lib/core/pose/pose_series.dart` | VER-003-001<br>VER-003-009<br>VER-003-104 | T-003-002<br>T-003-021 |
| FR-003-015 | ARC-003-006<br>ARC-003-001 | DD-003-004<br>DD-003-042 | `lib/core/pose/pose_quality.dart`<br>`lib/ui/analyzing_page.dart`<br>`lib/ui/result_page.dart` | VER-003-003<br>VER-003-104 | T-003-011 |
| FR-003-016 | ARC-003-002<br>ARC-003-005 | DD-003-020<br>DD-003-021<br>DD-003-023<br>DD-003-042 | `ios/Runner/AppDelegate.swift`<br>`ios/Runner/PoseAnalyzer.swift`<br>`ios/Runner/SceneDelegate.swift`<br>`ios/Runner/SwingDevicePlugin.swift`<br>`lib/app/analysis_service.dart`<br>`lib/platform/device_gateway.dart`<br>`lib/ui/analyzing_page.dart`<br>`lib/ui/result_page.dart` | VER-003-011<br>VER-003-013<br>VER-003-101<br>VER-003-105 | T-003-015 |
| FR-003-020 | ARC-003-007 | DD-003-010<br>DD-003-011<br>DD-003-012<br>DD-003-014 | `lib/core/swing/body_signal.dart`<br>`lib/core/swing/swing_detector.dart` | VER-003-004<br>VER-003-005<br>VER-003-107 | T-003-012 |
| FR-003-021 | ARC-003-002<br>ARC-003-001 | DD-003-013<br>DD-003-043 | `lib/app/analysis_service.dart`<br>`lib/core/swing/swing.dart`<br>`lib/ui/player_page.dart`<br>`lib/ui/skeleton_painter.dart` | VER-003-006<br>VER-003-011<br>VER-003-015<br>VER-003-112 | T-003-040 |
| FR-003-022 | ARC-003-008 | DD-003-015 | `lib/core/advice/metrics.dart` | VER-003-005<br>VER-003-007<br>VER-003-107 | T-003-013 |
| FR-003-023 | ARC-003-008 | DD-003-016<br>DD-003-042 | `lib/core/advice/advice.dart`<br>`lib/ui/analyzing_page.dart`<br>`lib/ui/result_page.dart` | VER-003-008<br>VER-003-015<br>VER-003-101 | T-003-014 |
| FR-003-024 | ARC-003-008 | DD-003-014<br>DD-003-015 | `lib/core/advice/metrics.dart`<br>`lib/core/swing/swing_detector.dart` | VER-003-004<br>VER-003-007 | T-003-013 |
| FR-003-025 | ARC-003-008 | DD-003-017<br>DD-003-042 | `lib/core/advice/advice.dart`<br>`lib/ui/analyzing_page.dart`<br>`lib/ui/result_page.dart` | VER-003-008<br>VER-003-015<br>VER-003-101 | T-003-014 |
| FR-003-026 | ARC-003-008 | DD-003-018<br>DD-003-042 | `lib/core/advice/rotation.dart`<br>`lib/ui/analyzing_page.dart`<br>`lib/ui/result_page.dart` | VER-003-009 | T-003-013 |
| FR-003-030 | ARC-003-001 | DD-003-043 | `lib/ui/player_page.dart`<br>`lib/ui/skeleton_painter.dart` | VER-003-015<br>VER-003-112 | T-003-041 |
| FR-003-031 | ARC-003-001 | DD-003-043 | `lib/ui/player_page.dart`<br>`lib/ui/skeleton_painter.dart` | VER-003-015<br>VER-003-112 | T-003-041 |
| FR-003-040 | ARC-003-001<br>ARC-003-009 | DD-003-031<br>DD-003-040 | `lib/data/recording.dart`<br>`lib/data/recording_store.dart`<br>`lib/ui/home_page.dart` | VER-003-010<br>VER-003-015 | T-003-003 |
| FR-003-041 | ARC-003-001<br>ARC-003-009 | DD-003-031<br>DD-003-040 | `lib/data/recording.dart`<br>`lib/data/recording_store.dart`<br>`lib/ui/home_page.dart` | VER-003-010<br>VER-003-015<br>VER-003-109 | T-003-003<br>T-003-052 |
| FR-003-042 | ARC-003-008 | DD-003-019<br>DD-003-042 | `lib/core/advice/advice.dart`<br>`lib/ui/analyzing_page.dart`<br>`lib/ui/result_page.dart` | VER-003-008<br>VER-003-112 | T-003-051 |
| FR-003-043 | ARC-003-003 | DD-003-020<br>DD-003-024 | `ios/Runner/AppDelegate.swift`<br>`ios/Runner/SceneDelegate.swift`<br>`ios/Runner/SwingDevicePlugin.swift`<br>`lib/platform/device_gateway.dart` | VER-003-013<br>VER-003-015<br>VER-003-109 | T-003-022<br>T-003-052 |
| FR-003-044 | ARC-003-001<br>ARC-003-009 | DD-003-034<br>DD-003-044 | `lib/data/settings.dart`<br>`lib/ui/settings_page.dart` | VER-003-010<br>VER-003-015 | T-003-004 |
| FR-003-050 | ARC-003-009<br>ARC-003-010 | DD-003-033 | `lib/core/motion/sensor_stream.dart`<br>`lib/data/recording.dart` | VER-003-012 | T-003-060 |
| FR-003-051 | ARC-003-010 | DD-003-050 | `lib/core/motion/motion_source.dart`<br>`lib/core/motion/sensor_stream.dart` | VER-003-012 | T-003-060 |
| FR-003-052 | ARC-003-009 | DD-003-033 | `lib/core/motion/sensor_stream.dart`<br>`lib/data/recording.dart` | VER-003-012 | T-003-060 |
| FR-003-053 | ARC-003-010 | DD-003-050<br>DD-003-051 | `ios/Runner/Info.plist`<br>`lib/core/motion/motion_source.dart`<br>`lib/core/motion/sensor_stream.dart`<br>`test/architecture_test.dart` | VER-003-012<br>VER-003-014 | T-003-060 |
| FR-003-060 | ARC-003-011 | DD-003-052 | `.github/workflows/ipa.yml`<br>`/codemagic.yaml`<br>`/scripts/publish_github.sh` | VER-003-100<br>VER-003-111 | T-003-030<br>T-003-031 |
| NFR-003-001 | ARC-003-009 | DD-003-030 | `lib/data/json_file.dart` | VER-003-010 | T-003-003 |
| NFR-003-002 | ARC-003-009 | DD-003-031 | `lib/data/recording.dart`<br>`lib/data/recording_store.dart` | VER-003-010<br>VER-003-103 | T-003-003 |
| NFR-003-003 | ARC-003-009 | DD-003-032 | `lib/data/recording_store.dart` | VER-003-010<br>VER-003-011<br>VER-003-103 | T-003-003 |
| NFR-003-004 | ARC-003-009 | DD-003-013 | `lib/app/analysis_service.dart`<br>`lib/core/swing/swing.dart` | VER-003-006<br>VER-003-011 | T-003-040 |
| NFR-003-010 | ARC-003-011<br>ARC-003-012 | DD-003-051 | `ios/Runner/Info.plist`<br>`test/architecture_test.dart` | VER-003-014<br>VER-003-110 | T-003-006<br>T-003-053 |
| NFR-003-011 | ARC-003-011<br>ARC-003-012 | DD-003-051 | `ios/Runner/Info.plist`<br>`test/architecture_test.dart` | VER-003-014<br>VER-003-111 | T-003-006 |
| NFR-003-020 | ARC-003-005 | DD-003-023 | `ios/Runner/PoseAnalyzer.swift` | VER-003-105 | T-003-021<br>T-003-035 |
| NFR-003-021 | ARC-003-006<br>ARC-003-007<br>ARC-003-008 | DD-003-054 | `lib/core/analyze.dart` | VER-003-005<br>VER-003-105 | T-003-012 |
| NFR-003-022 | ARC-003-002 | DD-003-021 | `lib/app/analysis_service.dart` | VER-003-101 | T-003-032 |
| NFR-003-023 | ARC-003-004 | DD-003-022 | `ios/Runner/CaptureViewController.swift` | VER-003-102 | T-003-020<br>T-003-033 |
| NFR-003-030 | ARC-003-012 | DD-003-053 | `/.specify/scripts/check/trace.py` | VER-003-020 | T-003-005 |
| SC-003-001 | — | — | — | VER-003-101 | T-003-032 |
| SC-003-002 | — | — | — | VER-003-005 | T-003-012 |
| SC-003-003 | — | — | — | VER-003-107 | T-003-036 |
| SC-003-004 | — | — | — | VER-003-104 | T-003-034 |
| SC-003-005 | — | — | — | VER-003-110 | T-003-053 |
| SC-003-006 | — | — | — | VER-003-111 | T-003-031 |
| SC-003-007 | — | — | — | VER-003-012 | T-003-060 |
| SC-003-008 | — | — | — | VER-003-108 | T-003-034 |

## 2. ファイル → 詳細設計

| ファイル | 詳細設計 |
|---|---|
| `app/ios/Runner/AppDelegate.swift` | DD-003-020 |
| `app/ios/Runner/CaptureViewController.swift` | DD-003-022 |
| `app/ios/Runner/PoseAnalyzer.swift` | DD-003-023 |
| `app/ios/Runner/SceneDelegate.swift` | DD-003-020 |
| `app/ios/Runner/SwingDevicePlugin.swift` | DD-003-020, DD-003-024 |
| `app/lib/app/analysis_service.dart` | DD-003-013, DD-003-021 |
| `app/lib/core/advice/advice.dart` | DD-003-016, DD-003-017, DD-003-019 |
| `app/lib/core/advice/metrics.dart` | DD-003-015 |
| `app/lib/core/advice/rotation.dart` | DD-003-018 |
| `app/lib/core/analyze.dart` | DD-003-054 |
| `app/lib/core/math_util.dart` | DD-003-003, DD-003-010, DD-003-015 |
| `app/lib/core/motion/motion_source.dart` | DD-003-050 |
| `app/lib/core/motion/sensor_stream.dart` | DD-003-033, DD-003-050 |
| `app/lib/core/pose/pose_cleaner.dart` | DD-003-003 |
| `app/lib/core/pose/pose_quality.dart` | DD-003-004 |
| `app/lib/core/pose/pose_series.dart` | DD-003-001, DD-003-002 |
| `app/lib/core/pose/swap_fixer.dart` | DD-003-002 |
| `app/lib/core/swing/body_signal.dart` | DD-003-010 |
| `app/lib/core/swing/swing.dart` | DD-003-013 |
| `app/lib/core/swing/swing_detector.dart` | DD-003-011, DD-003-012, DD-003-014 |
| `app/lib/data/json_file.dart` | DD-003-030 |
| `app/lib/data/recording.dart` | DD-003-031, DD-003-033 |
| `app/lib/data/recording_store.dart` | DD-003-031, DD-003-032 |
| `app/lib/data/settings.dart` | DD-003-034 |
| `app/lib/main.dart` | DD-003-040 |
| `app/lib/platform/device_gateway.dart` | DD-003-020 |
| `app/lib/ui/analyzing_page.dart` | DD-003-042 |
| `app/lib/ui/app.dart` | DD-003-040 |
| `app/lib/ui/common.dart` | DD-003-040 |
| `app/lib/ui/home_page.dart` | DD-003-040 |
| `app/lib/ui/player_page.dart` | DD-003-043 |
| `app/lib/ui/result_page.dart` | DD-003-042 |
| `app/lib/ui/settings_page.dart` | DD-003-044 |
| `app/lib/ui/setup_page.dart` | DD-003-041 |
| `app/lib/ui/skeleton_painter.dart` | DD-003-043 |
| `app/test/advice_test.dart` | DD-003-016, DD-003-017, DD-003-019 |
| `app/test/analysis_service_test.dart` | DD-003-013, DD-003-021 |
| `app/test/architecture_test.dart` | DD-003-051 |
| `app/test/device_gateway_test.dart` | DD-003-020 |
| `app/test/metrics_test.dart` | DD-003-015 |
| `app/test/pose_cleaner_test.dart` | DD-003-003, DD-003-004 |
| `app/test/pose_series_test.dart` | DD-003-001 |
| `app/test/real_swings_test.dart` | DD-003-002, DD-003-003, DD-003-011, DD-003-012, DD-003-015, DD-003-054 |
| `app/test/recording_store_test.dart` | DD-003-030, DD-003-031, DD-003-032, DD-003-034 |
| `app/test/rotation_test.dart` | DD-003-018 |
| `app/test/sensor_extension_test.dart` | DD-003-033, DD-003-050 |
| `app/test/swap_fixer_test.dart` | DD-003-002 |
| `app/test/swing_detector_test.dart` | DD-003-010, DD-003-011, DD-003-012, DD-003-014 |
| `app/test/swing_test.dart` | DD-003-013 |
| `app/test/ui_test.dart` | DD-003-040, DD-003-041, DD-003-042, DD-003-043, DD-003-044 |
