import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_state_provider.dart';

/// A small language switch for the hero (Login): the current language's
/// code in a translucent pill; the menu lists each language in its own
/// words. The choice is kept on the device (AppStateProvider).
class LanguagePill extends StatelessWidget {
  const LanguagePill({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final current = Localizations.localeOf(context).languageCode;
    final appState = context.read<AppStateProvider>();
    return PopupMenuButton<String>(
      key: const Key('login_language'),
      tooltip: '',
      position: PopupMenuPosition.under,
      onSelected: (code) => appState.setLocale(Locale(code)),
      itemBuilder: (context) => [
        for (final entry in languageNames.entries)
          CheckedPopupMenuItem(
            value: entry.key,
            checked: entry.key == current,
            child: Text(entry.value),
          ),
      ],
      child: Semantics(
        button: true,
        label: loc.languageCurrent(languageNames[current] ?? current),
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpace.minTouch,
            minWidth: AppSpace.minTouch,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpace.s12,
                AppSpace.s4,
                AppSpace.s8,
                AppSpace.s4,
              ),
              decoration: BoxDecoration(
                color: c.heroControl,
                borderRadius: AppRadius.fullAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.language_outlined,
                    size: AppIconSize.sm,
                    color: c.onHero,
                  ),
                  const SizedBox(width: AppSpace.s4),
                  Text(
                    current.toUpperCase(),
                    style: AppType.label.copyWith(color: c.onHero),
                  ),
                  Icon(
                    Icons.expand_more,
                    size: AppIconSize.sm,
                    color: c.onHero,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
