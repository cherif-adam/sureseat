import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_error.dart';
import '../core/error_messages.dart';
import '../core/legal.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/phone_actions.dart';

/// Sign up: the same hero and sheet as Login, shorter, with a back button;
/// the fields in two groups, checked as the user types once they were
/// wrong, and the 18+ and terms errors under their boxes. The password
/// needs 8 characters with letters and digits. Once the account
/// exists, the router opens the app.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  late final _authService = AuthService();
  bool _isLoading = false;
  bool _acceptedTerms = false;
  bool _termsError = false;
  bool _adult = false;
  bool _adultError = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final valid = _formKey.currentState!.validate();
    setState(() {
      _termsError = !_acceptedTerms;
      _adultError = !_adult;
    });
    if (!valid || !_acceptedTerms || !_adult) return;
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await _authService.signUp(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text,
        fullName: _nameCtrl.text.trim(),
        adultConfirmed: _adult,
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
            overrides: {
              AppErrorKind.duplicate: loc.errorEmailTaken,
              // Supabase Auth refused the password (weak_password).
              if (e is AppException && e.code == 'weak_password')
                AppErrorKind.validation: loc.passwordRule,
            },
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    return AuthLayout(
      heroFraction: 0.22,
      motif: MotifPlacement.end,
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            color: c.onHero,
            style: IconButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: AlignmentDirectional.centerStart,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const SizedBox(height: AppSpace.s8),
          Semantics(
            header: true,
            child: Text(
              loc.registerTitle,
              style: AppType.title.copyWith(color: c.onHero),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            loc.registerTagline,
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
              _GroupLabel(loc.registerSectionYou),
              AppTextField(
                key: const Key('register_name'),
                label: loc.fullNameLabel,
                hint: loc.fullNameHint,
                icon: Icons.person_outline,
                // The database allows 80 characters (migration 0006).
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                controller: _nameCtrl,
                autofillHints: const [AutofillHints.name],
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return loc.nameRequired;
                  if (v.trim().length < 3) return loc.minChars(3);
                  return null;
                },
              ),
              const SizedBox(height: AppSpace.s24),
              _GroupLabel(loc.registerSectionSignIn),
              AppTextField(
                key: const Key('register_email'),
                label: loc.emailLabel,
                hint: loc.emailHint,
                icon: Icons.mail_outline,
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                autofillHints: const [AutofillHints.email],
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return loc.emailRequired;
                  if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(v.trim())) {
                    return loc.emailInvalid;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpace.s16),
              AppTextField.password(
                key: const Key('register_password'),
                label: loc.passwordLabel,
                hint: loc.minChars(Legal.passwordMinLength),
                helper: loc.passwordRule,
                controller: _passwordCtrl,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) {
                  if (v == null || v.isEmpty) return loc.passwordRequired;
                  if (!isStrongPassword(v)) return loc.passwordRule;
                  return null;
                },
              ),
              const SizedBox(height: AppSpace.s16),
              AppTextField.password(
                key: const Key('register_confirm'),
                label: loc.confirmPasswordLabel,
                controller: _confirmCtrl,
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _register(),
                validator: (v) =>
                    v != _passwordCtrl.text ? loc.passwordsDontMatch : null,
              ),
              const SizedBox(height: AppSpace.s16),
              _TermsCheckbox(
                key: const Key('register_adult'),
                value: _adult,
                error: _adultError ? loc.adultRequired : null,
                label: loc.adultLabel,
                onChanged: (v) => setState(() {
                  _adult = v;
                  if (v) _adultError = false;
                }),
              ),
              const SizedBox(height: AppSpace.s8),
              _TermsCheckbox(
                key: const Key('register_terms'),
                value: _acceptedTerms,
                error: _termsError ? loc.acceptTermsRequired : null,
                label: loc.acceptTermsLabel,
                onChanged: (v) => setState(() {
                  _acceptedTerms = v;
                  if (v) _termsError = false;
                }),
              ),
              const _LegalLinks(),
              const SizedBox(height: AppSpace.s24),
              AppButton.primary(
                key: const Key('register_submit'),
                label: loc.createMyAccount,
                loading: _isLoading,
                onPressed: _register,
              ),
              const SizedBox(height: AppSpace.s16),
              AuthSwitchRow(
                prompt: loc.haveAccountPrompt,
                action: loc.signIn,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpace.s12),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: AppType.caption.copyWith(
            color: context.colors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// A checkbox with its sentence; the whole row toggles it, and an error
/// shows under it until it is ticked.
/// The two texts the terms box accepts, opened in the browser.
class _LegalLinks extends StatelessWidget {
  const _LegalLinks();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    Widget link(Key key, String label, LegalPage page) => TextButton(
      key: key,
      style: TextButton.styleFrom(
        foregroundColor: c.action,
        minimumSize: const Size(0, AppSpace.minTouch),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.s8),
        textStyle: AppType.label.copyWith(decoration: TextDecoration.underline),
      ),
      onPressed: () => openExternal(context, Legal.pageUrl(page, lang)),
      child: Text(label),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSpace.s40),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            loc.readTermsAndPrivacy,
            style: AppType.caption.copyWith(color: c.muted),
          ),
          link(
            const Key('register_open_terms'),
            loc.termsOfUse,
            LegalPage.terms,
          ),
          link(
            const Key('register_open_privacy'),
            loc.privacyPolicy,
            LegalPage.privacy,
          ),
        ],
      ),
    );
  }
}

class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
    this.error,
  });

  final bool value;
  final String label;
  final String? error;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: InkWell(
            onTap: () => onChanged(!value),
            borderRadius: AppRadius.mdAll,
            child: Row(
              children: [
                Checkbox(
                  value: value,
                  isError: error != null,
                  onChanged: (v) => onChanged(v ?? false),
                ),
                const SizedBox(width: AppSpace.s4),
                Expanded(
                  child: Text(
                    label,
                    style: AppType.label.copyWith(
                      color: c.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpace.s12,
              top: AppSpace.s4,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline,
                  size: AppIconSize.sm,
                  color: c.danger,
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    error!,
                    style: AppType.caption.copyWith(color: c.danger),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
