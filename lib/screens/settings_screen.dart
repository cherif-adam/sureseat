import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/demo.dart';
import '../core/formatters.dart';
import '../core/legal.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../navigation/app_nav.dart';
import '../providers/app_state_provider.dart';
import '../services/auth_service.dart';
import '../widgets/data_export.dart';
import '../widgets/phone_actions.dart';

/// Profile → Settings: Preferences (language), Privacy and safety
/// (blocked users, download my data, delete account), Help (contact
/// support) and About (version and build, who made it, legal pages,
/// licences, credits).
/// Notifications join Preferences with push; no row before it works.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.authService});

  final AuthService? authService;

  /// Opens a link outside the app; true when something opened it. Tests
  /// replace it (as with Edit profile's photo picker).
  static Future<bool> Function(Uri uri) launch = (uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();

  /// "1.0.0 (2)": the installed build's version name and code.
  String? _version;

  /// While "Download my data" prepares the file.
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() => _version = '${info.version} (${info.buildNumber})');
      }
    } catch (_) {
      // No version line rather than a wrong one.
    }
  }

  Future<void> _downloadData() async {
    setState(() => _exporting = true);
    await downloadMyData(context, service: _authService);
    if (mounted) setState(() => _exporting = false);
  }

  Future<void> _pickLanguage() async {
    final loc = AppLocalizations.of(context);
    final appState = context.read<AppStateProvider>();
    final current = Localizations.localeOf(context).languageCode;
    await showAppBottomSheet<void>(
      context: context,
      title: loc.language,
      builder: (sheetContext) {
        final c = sheetContext.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final MapEntry(key: code, value: name)
                in languageNativeNames.entries)
              Semantics(
                selected: code == current,
                inMutuallyExclusiveGroup: true,
                child: AppListRow(
                  key: Key('language_$code'),
                  title: name,
                  trailing: code == current
                      ? Icon(Icons.check, size: AppIconSize.sm, color: c.action)
                      : const SizedBox.shrink(),
                  onTap: () {
                    appState.setLocale(Locale(code));
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  /// An email to [Legal.supportEmail] with the app version on the first
  /// line; without an email app, the address with a Copy button.
  Future<void> _contactSupport() async {
    final loc = AppLocalizations.of(context);
    final uri = supportEmailUri(
      subject: loc.supportEmailSubject,
      body: '${loc.supportEmailBody(_version ?? '?')}\n\n',
    );
    var opened = false;
    try {
      opened = await SettingsScreen.launch(uri);
    } catch (_) {
      opened = false;
    }
    if (opened || !mounted) return;
    AppSnackbar.show(
      context,
      loc.supportNoEmailApp(Formats.of(context).ltr(Legal.supportEmail)),
      tone: StatusTone.warning,
      actionLabel: loc.copyAction,
      onAction: () async {
        await Clipboard.setData(const ClipboardData(text: Legal.supportEmail));
        if (mounted) AppSnackbar.success(context, loc.supportEmailCopied);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final email = _authService.currentUser?.email ?? '';
    final isDemo = Demo.isDemoEmail(email);
    final current = Localizations.localeOf(context).languageCode;
    Widget external() =>
        Icon(Icons.open_in_new, size: AppIconSize.sm, color: c.muted);
    return Scaffold(
      appBar: AppTopBar(title: loc.settingsTitle),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.screen,
          0,
          AppSpace.screen,
          AppSpace.s32,
        ),
        children: [
          AppSectionLabel(loc.sectionPreferences, first: true),
          AppCard(
            padding: EdgeInsetsDirectional.zero,
            child: AppListRow(
              key: const Key('settings_language'),
              icon: Icons.language_outlined,
              title: loc.language,
              trailing: Text(
                languageNativeNames[current] ?? current,
                style: AppType.body.copyWith(color: c.muted),
              ),
              onTap: _pickLanguage,
            ),
          ),
          AppSectionLabel(loc.sectionPrivacySafety),
          AppCard(
            padding: EdgeInsetsDirectional.zero,
            child: Column(
              children: [
                AppListRow(
                  key: const Key('settings_blocked'),
                  icon: Icons.block,
                  title: loc.blockedUsersTitle,
                  onTap: () => AppNav.openBlockedUsers(context),
                ),
                const SettingsDivider(),
                AppListRow(
                  key: const Key('settings_download_data'),
                  icon: Icons.download_outlined,
                  title: loc.downloadMyData,
                  subtitle: loc.downloadMyDataSubtitle,
                  trailing: _exporting
                      ? const SizedBox.square(
                          dimension: AppIconSize.sm,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : null,
                  onTap: _exporting ? null : _downloadData,
                ),
                // The shared demo account can't be deleted (0009).
                if (!isDemo) ...[
                  const SettingsDivider(),
                  AppListRow(
                    key: const Key('settings_delete_account'),
                    icon: Icons.delete_outline,
                    title: loc.deleteAccountTitle,
                    destructive: true,
                    onTap: () => AppNav.openDeleteAccount(context),
                  ),
                ],
              ],
            ),
          ),
          AppSectionLabel(loc.sectionHelp),
          AppCard(
            padding: EdgeInsetsDirectional.zero,
            child: AppListRow(
              key: const Key('settings_support'),
              icon: Icons.mail_outline,
              title: loc.contactSupport,
              subtitle: loc.contactSupportSubtitle,
              trailing: external(),
              onTap: _contactSupport,
            ),
          ),
          AppSectionLabel(loc.sectionAbout),
          AppCard(
            padding: EdgeInsetsDirectional.zero,
            child: Column(
              children: [
                AppListRow(
                  key: const Key('settings_version'),
                  icon: Icons.info_outline,
                  title: loc.versionTitle,
                  trailing: Text(
                    _version ?? '',
                    textDirection: TextDirection.ltr,
                    style: AppType.body.copyWith(
                      color: c.muted,
                      fontFeatures: AppType.tabular,
                    ),
                  ),
                ),
                const SettingsDivider(),
                // The name in Latin letters in every language, kept whole
                // (left to right) inside the Arabic sentence.
                AppListRow(
                  key: const Key('settings_developer'),
                  icon: Icons.code_rounded,
                  title: loc.developedBy(
                    Formats.of(context).ltr(Legal.developerName),
                  ),
                ),
                const SettingsDivider(),
                AppListRow(
                  key: const Key('settings_terms'),
                  icon: Icons.gavel_outlined,
                  title: loc.termsOfUse,
                  trailing: external(),
                  onTap: () => openExternal(
                    context,
                    Legal.pageUrl(LegalPage.terms, current),
                  ),
                ),
                const SettingsDivider(),
                AppListRow(
                  key: const Key('settings_privacy'),
                  icon: Icons.privacy_tip_outlined,
                  title: loc.privacyPolicy,
                  trailing: external(),
                  onTap: () => openExternal(
                    context,
                    Legal.pageUrl(LegalPage.privacy, current),
                  ),
                ),
                const SettingsDivider(),
                AppListRow(
                  key: const Key('settings_licences'),
                  icon: Icons.description_outlined,
                  title: loc.licences,
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: loc.appName,
                    applicationVersion: _version,
                  ),
                ),
                const SettingsDivider(),
                // CC BY 4.0: GeoNames is credited where the app lists what
                // it is built with (also on the licences page, main.dart).
                AppListRow(
                  key: const Key('settings_places_credit'),
                  icon: Icons.map_outlined,
                  title: loc.placesAttribution,
                ),
                // Debug builds only: the design system gallery, tree-shaken
                // from release builds.
                if (kDebugMode) ...[
                  const SettingsDivider(),
                  AppListRow(
                    key: const Key('settings_design_gallery'),
                    icon: Icons.palette_outlined,
                    title: loc.designGallery,
                    onTap: () => context.push(AppPaths.designSystem),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The support email: [Legal.supportEmail] with [subject] and [body],
/// encoded as RFC 6068 wants (spaces as %20, not +).
Uri supportEmailUri({required String subject, required String body}) => Uri(
  scheme: 'mailto',
  path: Legal.supportEmail,
  query:
      'subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}',
);

/// The divider between rows of a settings card, aligned with the text.
class SettingsDivider extends StatelessWidget {
  const SettingsDivider({super.key});

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    indent: AppSpace.s16 + AppSpace.s40 + AppSpace.s12,
  );
}
