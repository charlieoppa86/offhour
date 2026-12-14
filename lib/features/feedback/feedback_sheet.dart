import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/offhour_theme.dart';
import 'feedback_gateway.dart';

/// 설정 > 피드백 보내기 모달. 보냈으면 true로 닫힙니다.
Future<bool> showFeedbackSheet(BuildContext context) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const FeedbackSheet(),
  );
  return sent ?? false;
}

class FeedbackSheet extends ConsumerStatefulWidget {
  const FeedbackSheet({super.key});

  @override
  ConsumerState<FeedbackSheet> createState() => _FeedbackSheetState();
}

class _FeedbackSheetState extends ConsumerState<FeedbackSheet> {
  final _text = TextEditingController();
  var _sending = false;
  var _failed = false;

  bool get _ready => _text.text.trim().isNotEmpty;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _failed = false;
    });
    final ok = await ref.read(feedbackGatewayProvider).send(_text.text.trim());
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _sending = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.colors;
    return Padding(
      // 키보드가 올라오면 그만큼 위로
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('피드백 보내기', style: textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              '불편한 점이나 바라는 점을 자유롭게 적어 주세요. 운영자에게 바로 전달돼요',
              style: textTheme.bodyMedium?.copyWith(color: colors.text2),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              enabled: !_sending,
              autofocus: true,
              minLines: 5,
              maxLines: 8,
              maxLength: feedbackMax,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) {
                if (_failed) setState(() => _failed = false);
              },
              decoration: InputDecoration(
                hintText: '예: 지도에서 길찾기가 바로 열렸으면 좋겠어요',
                errorText: _failed ? '보내지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요' : null,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              // 글자를 쳐도 시트 전체가 아니라 버튼만 다시 그림
              child: ListenableBuilder(
                listenable: _text,
                builder: (_, _) => FilledButton.icon(
                  onPressed: _ready && !_sending ? _send : null,
                  icon: _sending
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Symbols.send),
                  label: const Text('보내기'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
