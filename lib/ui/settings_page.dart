// DD-003-044 設定の画面（FR-003-044）
import 'package:material_ui/material_ui.dart';

import '../data/settings.dart';
import 'common.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage(this.store, {super.key});
  final SettingsStore store;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _height = TextEditingController();
  AppSettings _s = const AppSettings();
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.store.load().then((s) {
      if (!mounted) return;
      setState(() => _s = s);
      final h = s.heightCm;
      if (h != null) _height.text = h.toStringAsFixed(h % 1 == 0 ? 0 : 1);
    });
  }

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final h = double.tryParse(_height.text.trim());
    if (h == null || h < AppSettings.minHeight || h > AppSettings.maxHeight) {
      setState(() => _error = '100〜230 の数で入れてください');
      return;
    }
    try {
      await widget.store.save(_s.copyWith(heightCm: h));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) await showFailure(context, e);
    }
  }

  Widget _choices(
    String title,
    List<int> values,
    int now,
    void Function(int) set,
  ) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: [
            for (final v in values)
              ButtonSegment(value: v, label: Text('$v 秒')),
          ],
          selected: {now},
          onSelectionChanged: (s) => setState(() => set(s.first)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('設定')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Panel(
          child: TextField(
            controller: _height,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: '身長（cm）',
              helperText: '収録と一緒に残します',
              errorText: _error,
            ),
          ),
        ),
        _choices(
          '開始ボタンを押してから撮影が始まるまで',
          AppSettings.countdownChoices,
          _s.countdownSeconds,
          (v) => _s = _s.copyWith(countdownSeconds: v),
        ),
        _choices(
          '撮影する長さ（素振り 1 回に約 6 秒）',
          AppSettings.recordChoices,
          _s.recordSeconds,
          (v) => _s = _s.copyWith(recordSeconds: v),
        ),
        const SizedBox(height: 8),
        FilledButton(onPressed: _save, child: const Text('保存する')),
      ],
    ),
  );
}
