import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_error.dart';
import '../core/error_messages.dart';
import '../design/design.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_controller.dart';

/// The states every list shares: loading, empty, error with retry, offline,
/// and pull-to-refresh. Offline is never shown as "nothing here".
///
/// [child] is the list itself, shown when there is data. It must be
/// scrollable (a ListView) so pull-to-refresh works.
///
/// - First load ([loading] with no data): a skeleton.
/// - Error with no data: the error page (offline, session expired, or the
///   mapped message), with a retry button.
/// - Error while data is on screen (a refresh failed): the data stays and a
///   banner on top says what happened.
/// - No error, no data: [empty].
class ListStateView extends StatelessWidget {
  const ListStateView({
    super.key,
    required this.loading,
    required this.error,
    required this.isEmpty,
    required this.onRefresh,
    required this.empty,
    required this.child,
    this.skeletonItemHeight = 96,
    this.padding = const EdgeInsets.all(AppSpace.s16),
  });

  final bool loading;
  final Object? error;
  final bool isEmpty;

  /// Reloads the data; used by pull-to-refresh and by the retry buttons.
  final Future<void> Function() onRefresh;

  /// Shown when the data loaded and there is nothing (a [StateView.empty]).
  final Widget empty;
  final Widget child;
  final double skeletonItemHeight;

  /// Padding of the skeleton, to line up with the list.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    if (isEmpty && loading) {
      return SkeletonList(itemHeight: skeletonItemHeight, padding: padding);
    }
    final Widget body;
    if (isEmpty) {
      body = FillScrollView(
        child: error != null
            ? StateView.error(error: error, onRetry: onRefresh)
            : empty,
      );
    } else if (error != null) {
      body = Column(
        children: [
          ErrorBanner(error: error, onRetry: onRefresh),
          Expanded(child: child),
        ],
      );
    } else {
      body = child;
    }
    return RefreshIndicator(
      color: context.colors.primary,
      onRefresh: onRefresh,
      child: body,
    );
  }
}

/// A centered state: icon, title, message and an optional button.
class StateView extends StatelessWidget {
  /// Nothing to show yet, with an optional action ("Offer a ride").
  const StateView.empty({
    super.key,
    required IconData this.icon,
    required String this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  }) : error = null,
       onRetry = null;

  /// An error: offline, session expired (button "Sign in again"), or the
  /// mapped message with a retry button.
  const StateView.error({
    super.key,
    required Object this.error,
    required this.onRetry,
  }) : icon = null,
       title = null,
       message = null,
       actionLabel = null,
       onAction = null;

  final IconData? icon;
  final String? title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Object? error;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    if (error == null) {
      return _StateLayout(
        icon: icon!,
        title: title!,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      );
    }
    final loc = AppLocalizations.of(context);
    final kind = AppException.from(error).kind;
    return switch (kind) {
      AppErrorKind.network => _StateLayout(
        key: const Key('state_offline'),
        icon: Icons.wifi_off_rounded,
        title: loc.stateOfflineTitle,
        message: loc.errorNetwork,
        actionLabel: loc.stateRetry,
        onAction: onRetry,
      ),
      AppErrorKind.sessionExpired => _StateLayout(
        key: const Key('state_session_expired'),
        icon: Icons.lock_clock_outlined,
        title: loc.stateSessionTitle,
        message: loc.errorSessionExpired,
        actionLabel: loc.stateSignInAgain,
        onAction: () => context.read<AuthController>().signOut(expired: true),
      ),
      _ => _StateLayout(
        key: const Key('state_error'),
        icon: Icons.error_outline_rounded,
        title: loc.stateErrorTitle,
        message: messageForKind(loc, kind),
        actionLabel: loc.stateRetry,
        onAction: onRetry,
      ),
    };
  }
}

class _StateLayout extends StatelessWidget {
  const _StateLayout({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final FutureOr<void> Function()? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSpace.s32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The brand's route motif, with the state's icon on it.
          RouteMotif.illustration(icon: icon),
          const SizedBox(height: AppSpace.s16),
          Semantics(
            header: true,
            child: Text(
              title,
              style: AppType.heading.copyWith(color: c.onSurface),
              textAlign: TextAlign.center,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              message!,
              style: AppType.body.copyWith(color: c.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpace.s24),
            _ActionButton(label: actionLabel!, onPressed: onAction!),
          ],
        ],
      ),
    );
  }
}

/// The state's button. While a retry runs, it shows a spinner and can't be
/// pressed again.
class _ActionButton extends StatefulWidget {
  const _ActionButton({required this.label, required this.onPressed});

  final String label;
  final FutureOr<void> Function() onPressed;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _busy = false;

  Future<void> _press() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppButton.secondary(
      key: const Key('state_action'),
      label: widget.label,
      loading: _busy,
      expand: false,
      onPressed: _press,
    );
  }
}

/// A thin bar above data that is still shown after a failed refresh.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.error, required this.onRetry});

  final Object error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loc = AppLocalizations.of(context);
    final offline = AppException.from(error).isNetwork;
    final fg = offline ? c.onPrimary : c.onDanger;
    return Material(
      key: const Key('state_banner'),
      color: offline ? c.onSurfaceVariant : c.danger,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpace.s16,
            AppSpace.s4,
            AppSpace.s4,
            AppSpace.s4,
          ),
          child: Row(
            children: [
              Icon(
                offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                color: fg,
                size: 20,
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Text(
                  offline ? loc.stateOfflineTitle : errorMessage(loc, error),
                  style: AppType.caption.copyWith(color: fg),
                ),
              ),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: Text(loc.stateRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder cards shown during a first load. A soft highlight sweeps
/// across them in the reading direction, unless the system asked for
/// reduced motion.
class SkeletonList extends StatefulWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 4,
    this.itemHeight = 96,
    this.padding = const EdgeInsetsDirectional.all(AppSpace.s16),
  });

  final int itemCount;
  final double itemHeight;
  final EdgeInsetsGeometry padding;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: AppMotion.shimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final list = ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: widget.padding,
      itemCount: widget.itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpace.s12),
      itemBuilder: (_, _) => Container(
        height: widget.itemHeight,
        decoration: BoxDecoration(
          color: c.skeleton,
          borderRadius: AppRadius.mdAll,
        ),
      ),
    );
    return Semantics(
      key: const Key('state_loading'),
      label: AppLocalizations.of(context).stateLoading,
      child: AppMotion.reduced(context)
          ? list
          : AnimatedBuilder(
              animation: _sweep,
              child: list,
              builder: (context, child) => ShaderMask(
                blendMode: BlendMode.srcATop,
                shaderCallback: (bounds) => LinearGradient(
                  colors: [c.skeleton, c.skeletonHighlight, c.skeleton],
                  stops: const [0.3, 0.5, 0.7],
                  transform: _Sweep(rtl ? 1 - _sweep.value : _sweep.value),
                ).createShader(bounds),
                child: child,
              ),
            ),
    );
  }
}

/// Moves the shimmer's gradient from one side of the box to the other.
class _Sweep extends GradientTransform {
  const _Sweep(this.t);

  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (2 * t - 1), 0, 0);
}

/// Makes a non-list state (empty, error) fill the viewport and scroll, so
/// pull-to-refresh works on it too.
class FillScrollView extends StatelessWidget {
  const FillScrollView({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Shows [error] as a floating snack bar with its mapped message, for
/// actions (book, accept, delete) rather than loads.
void showErrorSnackBar(
  BuildContext context,
  Object error, {
  Map<AppErrorKind, String> overrides = const {},
}) {
  final loc = AppLocalizations.of(context);
  AppSnackbar.error(context, errorMessage(loc, error, overrides: overrides));
}

/// Pull-to-refresh on a live list: returns [stream] unchanged plus a future
/// that completes at its first event (data or error), so the refresh
/// spinner stops once fresh data is on screen. Callers that wait for it
/// add [refreshTimeout], so a stream that never answers can't spin
/// forever.
({Stream<T> stream, Future<void> firstEvent}) withFirstEvent<T>(
  Stream<T> stream,
) {
  final first = Completer<void>();
  void done() {
    if (!first.isCompleted) first.complete();
  }

  final watched = stream.transform(
    StreamTransformer<T, T>.fromHandlers(
      handleData: (data, sink) {
        done();
        sink.add(data);
      },
      handleError: (error, stack, sink) {
        done();
        sink.addError(error, stack);
      },
    ),
  );
  return (stream: watched, firstEvent: first.future);
}

/// How long pull-to-refresh on a live list waits for the first event.
const refreshTimeout = Duration(seconds: 20);
