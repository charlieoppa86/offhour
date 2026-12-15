import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/regions.dart';
import '../../theme/offhour_theme.dart';
import 'submission_gateway.dart';

/// SCR-016 행사 제보. 검색 "알려주세요"에서 오면 [initialTitle]이 채워져 있습니다.
class SubmitScreen extends ConsumerStatefulWidget {
  const SubmitScreen({super.key, this.initialTitle});

  final String? initialTitle;

  @override
  ConsumerState<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends ConsumerState<SubmitScreen> {
  late final _title = TextEditingController(
    text: _clip(widget.initialTitle?.trim() ?? ''),
  );
  final _link = TextEditingController();
  final _linkFocus = FocusNode();
  final _region = ValueNotifier<String?>(null);

  /// 버튼·나가기 확인이 들을 값 (글자를 쳐도 폼 전체는 다시 그려지지 않음)
  late final _inputs = Listenable.merge([_title, _link, _region]);
  String? _linkError;
  bool _sending = false;

  static String _clip(String s) =>
      String.fromCharCodes(s.runes.take(submissionTitleMax));

  @override
  void initState() {
    super.initState();
    _linkFocus.addListener(() {
      if (!_linkFocus.hasFocus) _checkLink();
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _link.dispose();
    _linkFocus.dispose();
    _region.dispose();
    super.dispose();
  }

  /// 링크 칸을 벗어날 때: https:// 붙여 보고, 안 되면 안내 (UC-02·05)
  void _checkLink() {
    final raw = _link.text.trim();
    if (raw.isEmpty) {
      setState(() => _linkError = null);
      return;
    }
    final fixed = normalizeLink(raw);
    setState(() {
      _linkError = fixed == null ? '링크 형식을 확인해 주세요' : null;
      if (fixed != null && fixed != _link.text) _link.text = fixed;
    });
  }

  bool get _ready =>
      _title.text.trim().isNotEmpty && normalizeLink(_link.text) != null;

  /// 처음과 다르게 입력했는지 (나가기 확인)
  bool get _dirty =>
      _title.text.trim() != _clip(widget.initialTitle?.trim() ?? '') ||
      _link.text.trim().isNotEmpty ||
      _region.value != null;

  Future<void> _submit() async {
    final url = normalizeLink(_link.text);
    if (url == null || _title.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref
        .read(submissionGatewayProvider)
        .submit(title: _title.text.trim(), url: url, region: _region.value);
    if (!mounted) return;
    setState(() => _sending = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok ? '제보 고마워요. 확인 후 등록할게요' : '제보를 보내지 못했어요. 인터넷 연결을 확인해 주세요',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    // 성공하면 이전 화면으로 (토스트는 앱 전체 메신저라 돌아간 화면에 보임)
    if (ok) Navigator.of(context).pop();
  }

  Future<void> _maybeLeave() async {
    if (_sending) return;
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showAdaptiveDialog<bool>(
      context: context,
      builder: (_) => const _LeaveDialog(),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: _inputs,
      builder: (_, child) => PopScope(
        canPop: !_sending && !_dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _maybeLeave();
        },
        child: child!,
      ),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('행사 제보'),
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: '닫기',
            onPressed: _maybeLeave,
            icon: const Icon(Symbols.close),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Text(
              '오프아워에 없는 팝업·전시·박람회를 알려주세요. 확인 후 등록하고 알려드릴게요',
              style: textTheme.bodyMedium?.copyWith(
                color: context.colors.text2,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _title,
              enabled: !_sending,
              maxLength: submissionTitleMax,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: '행사 이름',
                hintText: '예: ○○ 브랜드 성수 팝업',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _link,
              focusNode: _linkFocus,
              enabled: !_sending,
              keyboardType: TextInputType.url,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                // 고치기 시작하면 안내를 지우고, 칸을 벗어날 때 다시 검사
                if (_linkError != null) setState(() => _linkError = null);
              },
              onSubmitted: (_) => _checkLink(),
              decoration: InputDecoration(
                labelText: '링크',
                hintText: '인스타그램이나 홈페이지 주소',
                errorText: _linkError,
              ),
            ),
            const SizedBox(height: 20),
            DropdownButtonFormField<String?>(
              initialValue: _region.value,
              onChanged: _sending ? null : (v) => _region.value = v,
              decoration: const InputDecoration(labelText: '지역 (선택)'),
              items: [
                const DropdownMenuItem(child: Text('잘 모르겠어요')),
                for (final MapEntry(:key, :value) in Regions.names.entries)
                  DropdownMenuItem(value: key, child: Text(value)),
              ],
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            height: 52,
            child: ListenableBuilder(
              listenable: _inputs,
              builder: (_, _) => FilledButton(
                onPressed: _ready && !_sending ? _submit : null,
                child: _sending
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('제보하기'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// C-07 작성 중 나가기 확인. "나가기" → true
class _LeaveDialog extends StatelessWidget {
  const _LeaveDialog();

  @override
  Widget build(BuildContext context) {
    final cupertino = switch (Theme.of(context).platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => true,
      _ => false,
    };
    Widget action(
      String label, {
      required bool value,
      bool destructive = false,
    }) {
      void pop() => Navigator.of(context).pop(value);
      if (cupertino) {
        return CupertinoDialogAction(
          onPressed: pop,
          isDestructiveAction: destructive,
          child: Text(label),
        );
      }
      return TextButton(onPressed: pop, child: Text(label));
    }

    return AlertDialog.adaptive(
      title: const Text('작성 중인 내용이 사라져요'),
      actions: [
        action('계속 쓰기', value: false),
        action('나가기', value: true, destructive: true),
      ],
    );
  }
}
