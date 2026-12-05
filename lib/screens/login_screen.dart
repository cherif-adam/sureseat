import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../core/demo.dart';
import '../core/error_messages.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../navigation/app_nav.dart';
import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/language_pill.dart';

/// Sign in: the navy hero with the logo, the
/// name, the promise and the language pill; the form in a white sheet.
/// Once the session starts, the router opens the app.
class LoginScreen extends StatefulWidget {
  /// [sessionExpired]: the app came back here because the session ended
  /// without the user signing out; Login says so.
  const LoginScreen({super.key, this.sessionExpired = false});

  final bool sessionExpired;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  /// Created on the first sign-in, so the screen builds without a backend.
  late final _authService = AuthService();
  bool _isLoading = false;
  bool _demoLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AppSnackbar.error(
            context,
            AppLocalizations.of(context).errorSessionExpired,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await _authService.signIn(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
      );
      successHaptic();
    } catch (e) {
      if (mounted) {
        final loc = AppLocalizations.of(context);
        AppSnackbar.error(
          context,
          errorMessage(
            loc,
            e,
            overrides: {AppErrorKind.validation: loc.errorInvalidCredentials},
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Signs in to the shared demo account; the router then opens the
  /// app with the demo banner.
  Future<void> _tryDemo() async {
    FocusScope.of(context).unfocus();
    setState(() => _demoLoading = true);
    try {
      await _authService.signIn(email: Demo.email, password: Demo.password);
      successHaptic();
    } catch (e) {
      if (mounted) {
        final loc = AppLocalizations.of(context);
        AppSnackbar.error(
          context,
          errorMessage(
            loc,
            e,
            overrides: {AppErrorKind.validation: loc.demoUnavailable},
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _demoLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return AuthLayout(
      motif: MotifPlacement.around,
      hero: Column(
        children: [
          const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: LanguagePill(),
          ),
          const SizedBox(height: AppSpace.s8),
          const _Logo(),
          const SizedBox(height: AppSpace.s12),
          Semantics(
            header: true,
            child: Text(
              loc.appName,
              style: AppType.display.copyWith(color: c.onHero),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            loc.loginPromise,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: c.onHeroMuted),
          ),
        ],
      ),
      sheet: AutofillGroup(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.loginTitle,
                style: AppType.title.copyWith(color: c.onSurface),
              ),
              const SizedBox(height: AppSpace.s4),
              Text(
                loc.loginSubtitle,
                style: AppType.body.copyWith(color: c.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpace.s24),
              AppTextField(
                key: const Key('login_email'),
                label: loc.emailLabel,
                hint: loc.emailHint,
                icon: Icons.mail_outline,
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return loc.emailRequired;
                  if (!v.contains('@')) return loc.emailInvalid;
                  return null;
                },
              ),
              const SizedBox(height: AppSpace.s16),
              AppTextField.password(
                key: const Key('login_password'),
                label: loc.passwordLabel,
                controller: _passwordCtrl,
                onSubmitted: (_) => _login(),
                validator: (v) {
                  if (v == null || v.isEmpty) return loc.passwordRequired;
                  if (v.length < 6) return loc.minChars(6);
                  return null;
                },
              ),
              const SizedBox(height: AppSpace.s24),
              AppButton.primary(
                key: const Key('login_submit'),
                label: loc.signIn,
                loading: _isLoading,
                onPressed: _demoLoading ? null : _login,
              ),
              if (Demo.available) ...[
                const SizedBox(height: AppSpace.s16),
                AppDivider(label: loc.orDivider),
                const SizedBox(height: AppSpace.s16),
                AppButton.secondary(
                  key: const Key('login_try_demo'),
                  label: loc.tryDemo,
                  loading: _demoLoading,
                  onPressed: _isLoading || _demoLoading ? null : _tryDemo,
                ),
              ],
              const SizedBox(height: AppSpace.s16),
              AuthSwitchRow(
                prompt: loc.noAccountPrompt,
                action: loc.createAccountAction,
                actionKey: const Key('login_go_register'),
                onPressed: () => AppNav.openRegister(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The logo in a white disc.
class _Logo extends StatelessWidget {
  const _Logo();

  static const double _size = AppSpace.s72;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsetsDirectional.all(AppSpace.s4),
        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
        child: ClipOval(
          child: Image.asset(
            'assets/logo.png',
            width: _size,
            height: _size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => SizedBox.square(
              dimension: _size,
              child: Icon(
                Icons.directions_car_outlined,
                size: AppIconSize.md,
                color: c.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
