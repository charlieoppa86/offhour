import 'package:material_ui/material_ui.dart';

/// 화면 구현 전 자리 표시. 실제 화면을 만들면 지웁니다.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.screenId,
    required this.title,
    this.links = const [],
    this.showAppBar = true,
  });

  final String screenId;
  final String title;
  final List<(String label, VoidCallback onTap)> links;
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: showAppBar ? AppBar(title: Text(title)) : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                screenId,
                style: textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(title, style: textTheme.headlineSmall),
              const SizedBox(height: 24),
              for (final (label, onTap) in links) ...[
                OutlinedButton(onPressed: onTap, child: Text(label)),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
