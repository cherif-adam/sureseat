import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_error.dart';
import '../core/error_messages.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';
import '../services/auth_service.dart';
import '../services/avatar_service.dart';
import '../widgets/data_export.dart';

/// Profile → Settings → Delete account (a Google Play requirement): what goes and what stays,
/// an offer to download the data first, then the password again and a last
/// confirmation. `delete_my_account` (migration 0006) needs a sign-in under
/// 10 minutes old, so the password is checked by signing in again just
/// before. Afterwards the app signs out and returns to Login.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key, this.service, this.avatars});

  final AuthService? service;
  final AvatarService? avatars;

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  late final AuthService _auth = widget.service ?? AuthService();
  final _formKey = GlobalKey<FormState>();
  final _passwordCtrl = TextEditingController();
  bool _deleting = false;
  bool _exporting = false;

  /// Shown under the password field (wrong password, sign in again).
  String? _passwordError;

  @override
  void dispose() {
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    await downloadMyData(context, service: _auth);
    if (mounted) setState(() => _exporting = false);
  }

  Future<void> _delete() async {
    final loc = AppLocalizations.of(context);
    setState(() => _passwordError = null);
    if (!_formKey.currentState!.validate()) return;
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: loc.deleteAccountConfirmTitle,
      message: loc.deleteAccountConfirmBody,
      confirmLabel: loc.deleteAccountAction,
      cancelLabel: loc.cancel,
      destructive: true,
      icon: Icons.delete_forever_outlined,
      confirmKey: const Key('delete_account_confirm'),
    );
    if (!confirmed || !mounted) return;
    FocusScope.of(context).unfocus();
    setState(() => _deleting = true);
    final authController = context.read<AuthController>();
    try {
      await _auth.reauthenticate(_passwordCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() {
          _deleting = false;
          _passwordError = AppException.from(e).kind == AppErrorKind.validation
              ? loc.errorWrongPassword
              : null;
        });
        if (_passwordError == null) {
          AppSnackbar.error(context, errorMessage(loc, e));
        }
      }
      return;
    }
    // A Storage file isn't removed with the account: the photo goes first,
    // and nothing is deleted if that fails.
    try {
      await (widget.avatars ?? AvatarService()).deleteAllFiles();
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        AppSnackbar.error(context, errorMessage(loc, e));
      }
      return;
    }
    try {
      await _auth.deleteMyAccount();
    } catch (e) {
      if (mounted) {
        final reauth = AppException.from(e).code == 'SS007';
        setState(() {
          _deleting = false;
          _passwordError = reauth ? loc.deleteAccountReauth : null;
        });
        if (!reauth) AppSnackbar.error(context, errorMessage(loc, e));
      }
      return;
    }
    if (!mounted) return;
    AppSnackbar.success(context, loc.deleteAccountDone);
    // The account is gone: the router returns to Login.
    await authController.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppIconSize.sm, color: c.muted),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Text(text, style: AppType.body.copyWith(color: c.onSurface)),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppTopBar(title: loc.deleteAccountTitle),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpace.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.deleteAccountIntro,
                style: AppType.title.copyWith(color: c.onSurface),
              ),
              const SizedBox(height: AppSpace.s16),
              point(Icons.person_off_outlined, loc.deleteAccountWhatGoes),
              point(Icons.event_busy_outlined, loc.deleteAccountRidesCancelled),
              point(Icons.history_outlined, loc.deleteAccountWhatStays),
              point(Icons.warning_amber_rounded, loc.deleteAccountFinal),
              const SizedBox(height: AppSpace.s8),
              AppButton.secondary(
                key: const Key('delete_account_export'),
                label: loc.downloadMyData,
                icon: Icons.download_outlined,
                loading: _exporting,
                onPressed: _exporting || _deleting ? null : _export,
              ),
              const SizedBox(height: AppSpace.s24),
              Form(
                key: _formKey,
                child: AppTextField.password(
                  key: const Key('delete_account_password'),
                  label: loc.deleteAccountPasswordLabel,
                  controller: _passwordCtrl,
                  errorText: _passwordError,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _delete(),
                  validator: (v) =>
                      v == null || v.isEmpty ? loc.passwordRequired : null,
                ),
              ),
              const SizedBox(height: AppSpace.s24),
              AppButton.danger(
                key: const Key('delete_account_submit'),
                label: loc.deleteAccountAction,
                icon: Icons.delete_forever_outlined,
                loading: _deleting,
                onPressed: _deleting ? null : _delete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
