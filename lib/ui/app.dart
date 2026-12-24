// DD-003-040 アプリの入り口
import 'package:material_ui/material_ui.dart';

import '../app/analysis_service.dart';
import '../data/settings.dart';
import 'common.dart';
import 'home_page.dart';

/// 画面が使うもの一式。
class Services {
  const Services(this.analysis, this.settings);
  final AnalysisService analysis;
  final SettingsStore settings;
}

class SwingApp extends StatelessWidget {
  const SwingApp(this.services, {super.key});
  final Services services;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'スイング解析',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    home: HomePage(services),
  );
}
