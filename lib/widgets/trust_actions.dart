import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/error_messages.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../services/trust_service.dart';

/// The reason's label in the reader's language.
String reportReasonLabel(AppLocalizations loc, ReportReason reason) =>
    switch (reason) {
      ReportReason.spam => loc.reportReasonSpam,
      ReportReason.harassment => loc.reportReasonHarassment,
      ReportReason.inappropriate => loc.reportReasonInappropriate,
      ReportReason.dangerousDriving => loc.reportReasonDangerousDriving,
      ReportReason.noShow => loc.reportReasonNoShow,
      ReportReason.fakeProfile => loc.reportReasonFakeProfile,
      ReportReason.scam => loc.reportReasonScam,
      ReportReason.other => loc.reportReasonOther,
    };

/// Report a user, a ride and/or a message: a sheet with the reasons
/// and an optional text, then a thank-you. True when the report was sent.
Future<bool> reportFlow(
  BuildContext context, {
  String? userId,
  String? rideId,
  String? messageId,
  TrustService? service,
}) async {
  final loc = AppLocalizations.of(context);
  final sent = await showAppBottomSheet<bool>(
    context: context,
    title: messageId != null ? loc.reportMessageTitle : loc.reportTitle,
    builder: (_) => _ReportForm(
      service: service ?? TrustService(),
      userId: userId,
      rideId: rideId,
      messageId: messageId,
    ),
  );
  if ((sent ?? false) && context.mounted) {
    AppSnackbar.success(context, loc.reportSent);
  }
  return sent ?? false;
}

class _ReportForm extends StatefulWidget {
  const _ReportForm({
    required this.service,
    this.userId,
    this.rideId,
    this.messageId,
  });

  final TrustService service;
  final String? userId;
  final String? rideId;
  final String? messageId;

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _details = TextEditingController();
  ReportReason? _reason;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null) return;
    final loc = AppLocalizations.of(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.service.report(
        userId: widget.userId,
        rideId: widget.rideId,
        messageId: widget.messageId,
        reason: reason,
        details: _details.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = errorMessage(loc, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    // Like the cancel sheet: the question, the reasons as choice chips, an
    // optional text, one primary action and a way out. Scrolls on a small
    // phone or with large text.
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            loc.reportIntro,
            style: AppType.body.copyWith(color: c.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpace.s16),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final reason in ReportReason.values)
                ChoiceChip(
                  key: Key('report_reason_${reason.code}'),
                  label: Text(reportReasonLabel(loc, reason)),
                  selected: reason == _reason,
                  onSelected: _sending
                      ? null
                      : (on) => setState(() => _reason = on ? reason : null),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          AppTextField(
            key: const Key('report_details'),
            label: loc.reportDetailsLabel,
            hint: loc.reportDetailsHint,
            controller: _details,
            maxLines: 3,
            // The database keeps 1000 characters (migration 0007).
            inputFormatters: [LengthLimitingTextInputFormatter(1000)],
            textInputAction: TextInputAction.newline,
            keyboardType: TextInputType.multiline,
            enabled: !_sending,
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              _error!,
              key: const Key('report_error'),
              style: AppType.caption.copyWith(color: c.danger),
            ),
          ],
          const SizedBox(height: AppSpace.s16),
          AppButton.primary(
            key: const Key('report_send'),
            label: loc.reportSend,
            loading: _sending,
            onPressed: _reason == null || _sending ? null : _send,
          ),
          const SizedBox(height: AppSpace.s8),
          Center(
            child: AppButton.text(
              key: const Key('report_cancel'),
              label: loc.cancel,
              onPressed: _sending
                  ? null
                  : () => Navigator.of(context).pop(false),
            ),
          ),
        ],
      ),
    );
  }
}

/// Block [name] after a confirmation that says what it does. True when the
/// block was saved.
Future<bool> blockFlow(
  BuildContext context, {
  required String userId,
  required String name,
  TrustService? service,
}) async {
  final loc = AppLocalizations.of(context);
  final shown = name.trim().isEmpty ? loc.aPassenger : name.trim();
  final confirmed = await showAppConfirmDialog(
    context: context,
    title: loc.blockConfirmTitle(shown),
    message: loc.blockConfirmBody,
    confirmLabel: loc.blockAction,
    cancelLabel: loc.cancel,
    destructive: true,
    icon: Icons.block,
    confirmKey: const Key('block_confirm'),
  );
  if (!confirmed || !context.mounted) return false;
  try {
    await (service ?? TrustService()).block(userId);
    if (context.mounted) AppSnackbar.success(context, loc.blockDone(shown));
    return true;
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, errorMessage(loc, e));
    return false;
  }
}

enum _TrustAction { report, block }

/// The ⋮ menu next to another person (ride page, passenger row, chat):
/// Report and Block.
class TrustMenu extends StatelessWidget {
  const TrustMenu({
    super.key,
    required this.userId,
    required this.name,
    this.rideId,
    this.onBlocked,
    this.color,
    this.service,
  });

  final String userId;
  final String name;

  /// The ride the report is about, when there is one.
  final String? rideId;

  /// After a block (leave the page, reload the list...).
  final VoidCallback? onBlocked;
  final Color? color;
  final TrustService? service;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return PopupMenuButton<_TrustAction>(
      key: const Key('trust_menu'),
      icon: Icon(Icons.more_vert, color: color),
      tooltip: MaterialLocalizations.of(context).showMenuTooltip,
      onSelected: (action) async {
        switch (action) {
          case _TrustAction.report:
            await reportFlow(
              context,
              userId: userId,
              rideId: rideId,
              service: service,
            );
          case _TrustAction.block:
            if (await blockFlow(
              context,
              userId: userId,
              name: name,
              service: service,
            )) {
              onBlocked?.call();
            }
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const Key('trust_report'),
          value: _TrustAction.report,
          child: Text(loc.reportAction),
        ),
        PopupMenuItem(
          key: const Key('trust_block'),
          value: _TrustAction.block,
          child: Text(loc.blockAction),
        ),
      ],
    );
  }
}
