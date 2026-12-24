// DD-003-040 アプリの入り口
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app/analysis_service.dart';
import 'data/recording_store.dart';
import 'data/settings.dart';
import 'platform/device_gateway.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const device = ChannelDeviceGateway();
  final documents = Directory(await device.documentsPath());
  runApp(
    SwingApp(
      Services(
        AnalysisService(device, RecordingStore(documents)),
        SettingsStore(documents),
      ),
    ),
  );
}
