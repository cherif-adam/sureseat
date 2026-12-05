import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';

/// The demo banner: while the shared demo account is signed in, a
/// strip under the status bar says it is a demo whose data resets every
/// night. It sits above the app's navigator (MaterialApp.builder), so every
/// screen, sheet and dialog keeps it, and it can't be dismissed. The screens
/// below get the status bar padding removed: the banner took it.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDemo = context.select<AuthController, bool>((a) => a.isDemo);
    if (!isDemo) return child;
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      children: [
        AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppSystemBars.onCanvas,
          child: Material(
            key: const Key('demo_banner'),
            color: c.warningContainer,
            child: Semantics(
              container: true,
              header: true,
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  top: top + AppSpace.s4,
                  bottom: AppSpace.s4,
                  start: AppSpace.screen,
                  end: AppSpace.screen,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.science_outlined,
                      size: AppIconSize.sm,
                      color: c.warning,
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(
                        loc.demoBanner,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.caption.copyWith(
                          color: c.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
      ],
    );
  }
}
