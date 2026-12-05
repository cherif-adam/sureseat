import 'package:flutter/material.dart';

import '../core/error_messages.dart';
import '../core/labels.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../models/ride.dart';
import '../services/booking_service.dart';
import '../services/ride_service.dart';

/// A cancellation's reason: a ready-made [code] (stored as is and shown in
/// the reader's language, see `cancelReasonText`) and optional free [text].
typedef CancelReason = ({String? code, String? text});

/// The ready-made reasons, in the order the sheet shows them.
const driverReasonCodes = ['schedule_change', 'car_breakdown', 'other'];
const passengerReasonCodes = ['schedule_change', 'other_transport', 'other'];

/// Asks why, before a cancellation: a few ready-made
/// reasons and an optional text (≤ 300 characters, the database's limit).
/// When [reasonRequired], a reason must be picked, and "Other" needs a few
/// words. Returns the reason, or null when the user keeps the ride or
/// booking.
Future<CancelReason?> showCancelSheet(
  BuildContext context, {
  required String title,
  required String message,
  required bool reasonRequired,
  required List<String> codes,
}) => showAppBottomSheet<CancelReason>(
  context: context,
  title: title,
  builder: (_) => CancelSheet(
    message: message,
    reasonRequired: reasonRequired,
    codes: codes,
  ),
);

class CancelSheet extends StatefulWidget {
  const CancelSheet({
    super.key,
    required this.message,
    required this.reasonRequired,
    required this.codes,
  });

  final String message;
  final bool reasonRequired;
  final List<String> codes;

  static const maxReason = 300;

  @override
  State<CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<CancelSheet> {
  final _reason = TextEditingController();
  String? _code;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final loc = AppLocalizations.of(context);
    final text = _reason.text.trim();
    if (widget.reasonRequired &&
        (_code == null || (_code == 'other' && text.isEmpty))) {
      setState(
        () => _error = _code == null
            ? loc.cancelReasonRequired
            : loc.cancelReasonOtherRequired,
      );
      return;
    }
    Navigator.of(
      context,
    ).pop<CancelReason>((code: _code, text: text.isEmpty ? null : text));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.message,
            style: AppType.body.copyWith(color: c.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpace.s16),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final (i, code) in widget.codes.indexed)
                ChoiceChip(
                  key: Key('cancel_preset_$i'),
                  label: Text(cancelReasonLabel(loc, code)),
                  selected: _code == code,
                  onSelected: (on) => setState(() {
                    _code = on ? code : null;
                    _error = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          AppTextField(
            key: const Key('cancel_reason'),
            controller: _reason,
            label: _code == 'other' && widget.reasonRequired
                ? loc.cancelReasonDetails
                : loc.cancelReasonDetailsOptional,
            hint: '',
            maxLines: 3,
            maxLength: CancelSheet.maxReason,
            errorText: _error,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
          ),
          const SizedBox(height: AppSpace.s16),
          AppButton.danger(
            key: const Key('cancel_confirm'),
            label: loc.cancelConfirm,
            onPressed: _confirm,
          ),
          const SizedBox(height: AppSpace.s8),
          Center(
            child: AppButton.text(
              key: const Key('cancel_keep'),
              label: loc.cancelKeep,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

/// The driver cancels [ride] with a reason (cancel_ride: its bookings are
/// cancelled too, nothing is deleted). True when it was cancelled.
Future<bool> cancelRideFlow(
  BuildContext context,
  Ride ride, {
  RideService? service,
}) async {
  final loc = AppLocalizations.of(context);
  final reason = await showCancelSheet(
    context,
    title: loc.cancelRideTitle,
    message: loc.cancelRideBody,
    reasonRequired: true,
    codes: driverReasonCodes,
  );
  if (reason == null || !context.mounted) return false;
  try {
    await (service ?? RideService()).cancelRide(
      ride.id,
      reason.code!,
      text: reason.text,
    );
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, errorMessage(loc, e));
    return false;
  }
  if (!context.mounted) return true;
  successHaptic();
  AppSnackbar.success(context, loc.rideCancelledToast);
  return true;
}

/// The passenger withdraws a request or cancels a booking (cancel_booking:
/// an accepted booking gives its seats back). True when it was cancelled.
Future<bool> cancelBookingFlow(
  BuildContext context,
  String bookingId, {
  BookingService? service,
}) async {
  final loc = AppLocalizations.of(context);
  final reason = await showCancelSheet(
    context,
    title: loc.cancelBookingTitle,
    message: loc.cancelBookingBody,
    reasonRequired: false,
    codes: passengerReasonCodes,
  );
  if (reason == null || !context.mounted) return false;
  try {
    await (service ?? BookingService()).cancelBooking(
      bookingId,
      code: reason.code,
      text: reason.text,
    );
  } catch (e) {
    if (context.mounted) AppSnackbar.error(context, errorMessage(loc, e));
    return false;
  }
  if (!context.mounted) return true;
  successHaptic();
  AppSnackbar.success(context, loc.bookingCancelledToast);
  return true;
}
