import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../services/contact_service.dart';

/// Opens [uri] outside the app (dialer, WhatsApp or the browser); says so
/// when nothing on the phone can open it.
Future<void> openExternal(BuildContext context, Uri uri) async {
  final loc = AppLocalizations.of(context);
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    AppSnackbar.error(context, loc.phoneOpenFailed);
  }
}

/// The other person's number with Call and WhatsApp, shown once a booking
/// is accepted (the database reveals it only then, migration 0006).
class PhoneActions extends StatelessWidget {
  const PhoneActions({super.key, required this.phone});

  /// `+216XXXXXXXX`.
  final String phone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.s4,
      children: [
        Text(
          formatPhone(phone),
          key: const Key('phone_number'),
          // A phone number reads left to right in Arabic too.
          textDirection: TextDirection.ltr,
          style: AppType.caption.copyWith(
            color: c.onSurfaceVariant,
            fontFeatures: AppType.tabular,
          ),
        ),
        AppButton.text(
          key: const Key('phone_call'),
          label: loc.callAction,
          icon: Icons.call_outlined,
          onPressed: () => openExternal(context, callUri(phone)),
        ),
        AppButton.text(
          key: const Key('phone_whatsapp'),
          label: loc.whatsAppAction,
          icon: Icons.message_outlined,
          onPressed: () => openExternal(context, whatsAppUri(phone)),
        ),
      ],
    );
  }
}

/// [PhoneActions] for [userId] on [rideId], loaded from `ride_contacts`;
/// nothing while loading, on error, or when that person gave no number.
class RidePhoneActions extends StatefulWidget {
  const RidePhoneActions({
    super.key,
    required this.rideId,
    required this.userId,
    this.service,
  });

  final String rideId;
  final String userId;
  final ContactService? service;

  @override
  State<RidePhoneActions> createState() => _RidePhoneActionsState();
}

class _RidePhoneActionsState extends State<RidePhoneActions> {
  String? _phone;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final phones = await (widget.service ?? ContactService()).rideContacts(
        widget.rideId,
      );
      if (mounted) setState(() => _phone = phones[widget.userId]);
    } catch (_) {
      // The chat stays available; no number rather than an error here.
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    return phone == null ? const SizedBox.shrink() : PhoneActions(phone: phone);
  }
}
