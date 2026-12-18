import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../theme/offhour_theme.dart';
import 'report_gateway.dart';
import '../../l10n/l10n.dart';
import '../../l10n/labels.dart';

/// SCR-015 정보 오류 신고 바텀시트 (`/event/:eventId/report`).
///
/// 오늘 이미 신고한 행사면(LS-08) 안내만 보여 줍니다.
/// 네트워크 오류는 시트 안에 표시합니다: 시트 위로는 토스트가 보이지 않기 때문입니다.
class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  static const memoLimit = 100;

  final _memo = TextEditingController();
  final _memoFocus = FocusNode();
  ReportReason? _reason;
  bool _sending = false;
  bool _failed = false;
  late bool _alreadyReported = ref
      .read(reportLogProvider)
      .contains(widget.eventId, ref.read(todayProvider));

  @override
  void dispose() {
    _memo.dispose();
    _memoFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      !_sending &&
      _reason != null &&
      (_reason != ReportReason.other || _memo.text.trim().isNotEmpty);

  void _select(ReportReason? reason) {
    setState(() {
      _reason = reason;
      _failed = false;
    });
    if (reason == ReportReason.other) {
      // 입력창이 그려진 뒤 키보드를 올림
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _memoFocus.requestFocus(),
      );
    } else {
      _memoFocus.unfocus();
    }
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final thanks = context.l10n.reportThanks;
    setState(() {
      _sending = true;
      _failed = false;
    });
    final result = await ref
        .read(reportGatewayProvider)
        .submit(
          eventId: widget.eventId,
          reason: _reason!,
          memo: _reason == ReportReason.other ? _memo.text.trim() : null,
        );
    if (!mounted) return;

    switch (result) {
      case ReportResult.created:
        await ref
            .read(reportLogProvider)
            .add(widget.eventId, ref.read(todayProvider));
        navigator.pop();
        // 시트가 닫힌 뒤 상세 화면에 보임
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(thanks),
              duration: const Duration(seconds: 3),
            ),
          );
      case ReportResult.duplicate:
        await ref
            .read(reportLogProvider)
            .add(widget.eventId, ref.read(todayProvider));
        setState(() => _alreadyReported = true);
      case ReportResult.failed:
        setState(() {
          _sending = false;
          _failed = true; // 선택·입력은 그대로
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // 기타 입력 때 키보드 위로 시트를 올려 제출 버튼이 보이게 (UC-05)
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: _alreadyReported
              ? const _AlreadyReported()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        context.l10n.reportTitle,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    RadioGroup<ReportReason>(
                      groupValue: _reason,
                      onChanged: _sending ? (_) {} : _select,
                      child: Column(
                        children: [
                          for (final r in ReportReason.values)
                            RadioListTile<ReportReason>(
                              value: r,
                              title: Text(r.label(context.l10n)),
                              enabled: !_sending,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_reason == ReportReason.other)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                        child: TextField(
                          controller: _memo,
                          focusNode: _memoFocus,
                          enabled: !_sending,
                          maxLength: memoLimit,
                          maxLengthEnforcement: MaxLengthEnforcement.enforced,
                          minLines: 2,
                          maxLines: 4,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: context.l10n.reportHint,
                          ),
                        ),
                      ),
                    if (_failed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Text(
                          context.l10n.connectionUnstable,
                          style: textTheme.bodyMedium?.copyWith(
                            color: context.colors.urgent,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                      child: SizedBox(
                        height: 52,
                        // 메모를 쳐도 시트 전체가 아니라 버튼만 다시 그림
                        child: ListenableBuilder(
                          listenable: _memo,
                          builder: (_, _) => FilledButton(
                            onPressed: _canSubmit ? _submit : null,
                            child: _sending
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(context.l10n.reportSend),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// 에러(중복): 오늘 이미 신고한 행사
class _AlreadyReported extends StatelessWidget {
  const _AlreadyReported();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.task_alt, size: 48, color: colors.text3),
          const SizedBox(height: 12),
          Text(
            context.l10n.reportDuplicate,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
