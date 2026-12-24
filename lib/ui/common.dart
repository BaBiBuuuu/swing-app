// DD-003-040〜044 で共に使う画面部品
import 'package:material_ui/material_ui.dart';

import '../platform/device_gateway.dart';

const fixColor = Color(0xFFD84315);
const goodColor = Color(0xFF2E7D32);
const mutedColor = Color(0xFF607D8B);

ThemeData appTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1B7F4B)),
  scaffoldBackgroundColor: const Color(0xFFF4F7F5),
  textTheme: const TextTheme(
    bodyMedium: TextStyle(fontSize: 16, height: 1.5),
    bodyLarge: TextStyle(fontSize: 17, height: 1.5),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(56),
      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      textStyle: const TextStyle(fontSize: 16),
    ),
  ),
);

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color, this.onTap});
  final Widget child;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    color: color ?? Colors.white,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: color ?? const Color(0xFF263238),
      ),
    ),
  );
}

/// 失敗を、何が起きたかと、どうすればよいかで知らせる。
Future<void> showFailure(BuildContext context, Object error) {
  final f = error is DeviceFailure
      ? error
      : DeviceFailure.fromCode('failed', '$error');
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(f.title),
      content: Text(f.remedy),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('閉じる')),
      ],
    ),
  );
}

String formatDate(DateTime t) =>
    '${t.month}月${t.day}日 ${t.hour}:${t.minute.toString().padLeft(2, '0')}';
