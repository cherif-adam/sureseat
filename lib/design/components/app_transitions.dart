import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/colors.dart';
import '../tokens/motion.dart';

/// Material motion on the motion tokens:
/// - shared axis X for pushing a page: the new page comes 30 dp from the
///   end side and fades in while the old one leaves towards the start and
///   fades to the canvas (mirrored in right-to-left);
/// - fade-through between tabs and into or out of the app (Login ↔ app):
///   out, then in, opacity only (no scale: B11).
/// Both are instant when the system asks for reduced motion.
const Curve _axisCurve = Curves.fastOutSlowIn;
const Interval _fadeOut = Interval(0, 0.3, curve: Curves.easeIn);
const Interval _fadeIn = Interval(0.3, 1, curve: Curves.easeOut);
const Interval _throughOut = Interval(0, 0.35, curve: Curves.easeIn);
const Interval _throughIn = Interval(0.35, 1, curve: Curves.easeOut);

/// What a page does while it enters (its own animation).
enum PageEnter { sharedAxis, fadeThrough }

/// A page's transition: [enter] on [animation], and the shared-axis exit on
/// [secondaryAnimation] (what covers a page is always a pushed page).
///
/// The widget structure never changes with the values, so the page keeps
/// its state during the transition.
class AppPageTransition extends StatelessWidget {
  const AppPageTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
    this.enter = PageEnter.sharedAxis,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final PageEnter enter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    final canvas = context.colors.background;
    final sign = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, child) {
        final a = animation.value;
        final s = secondaryAnimation.value;
        final axis = enter == PageEnter.sharedAxis;
        final inShift = axis ? 1 - _axisCurve.transform(a) : 0.0;
        final outShift = _axisCurve.transform(s);
        final opacityIn = axis ? _fadeIn.transform(a) : _throughIn.transform(a);
        final opacityOut = 1 - _fadeOut.transform(s);
        return ColoredBox(
          // While leaving, the page fades to the canvas, not to black.
          color: s > 0 ? canvas : const Color(0x00000000),
          child: Opacity(
            opacity: (opacityIn * opacityOut).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(sign * AppMotion.shift * (inShift - outShift), 0),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// The theme's page transition on Android: shared axis X, with Android's
/// predictive back: during a back gesture the page follows the finger
/// (the same transition, scrubbed), and the gesture can be cancelled.
class SharedAxisPageTransitionsBuilder extends PageTransitionsBuilder {
  const SharedAxisPageTransitionsBuilder();

  @override
  Duration get transitionDuration => AppMotion.slow;

  @override
  Duration get reverseTransitionDuration => AppMotion.slow;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return PredictiveBackScrubber(
      route: route,
      child: AppPageTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        child: child,
      ),
    );
  }
}

/// Fade-through for a page entering (Login, the app's shell).
Widget fadeThroughPage(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) => AppPageTransition(
  animation: animation,
  secondaryAnimation: secondaryAnimation,
  enter: PageEnter.fadeThrough,
  child: child,
);

/// Lets Android's predictive back gesture drive [route]'s transition.
///
/// Android sends the gesture to every listener; only the route that a back
/// press would pop takes it: the current route of a visible navigator (an
/// inactive tab's navigator has its tickers off) whose host routes are
/// current too (nothing pushed over the tabs).
class PredictiveBackScrubber extends StatefulWidget {
  const PredictiveBackScrubber({
    super.key,
    required this.route,
    required this.child,
  });

  final PageRoute<dynamic> route;
  final Widget child;

  @override
  State<PredictiveBackScrubber> createState() => _PredictiveBackScrubberState();
}

class _PredictiveBackScrubberState extends State<PredictiveBackScrubber>
    with WidgetsBindingObserver {
  bool _active = false;

  bool get _isTopMost {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
    final route = widget.route;
    if (!route.isCurrent || !route.popGestureEnabled) return false;
    var navigator = route.navigator;
    while (navigator != null) {
      final host = ModalRoute.of(navigator.context);
      if (host == null) return true;
      if (!host.isCurrent) return false;
      navigator = host.navigator;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    _active = !backEvent.isButtonEvent && _isTopMost;
    if (_active) {
      widget.route.handleStartBackGesture(progress: 1 - backEvent.progress);
    }
    return _active;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_active) {
      widget.route.handleUpdateBackGestureProgress(
        progress: 1 - backEvent.progress,
      );
    }
  }

  @override
  void handleCancelBackGesture() {
    if (_active) widget.route.handleCancelBackGesture();
    _active = false;
  }

  @override
  void handleCommitBackGesture() {
    if (_active) widget.route.handleCommitBackGesture();
    _active = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Keeps every child alive (each tab keeps its pages and scroll position)
/// and shows the one at [index]; switching fades through: the old child
/// fades out, then the new one fades in. Hidden children are offstage with
/// their tickers off; the leaving one ignores touches.
class FadeThroughStack extends StatefulWidget {
  const FadeThroughStack({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<FadeThroughStack> createState() => _FadeThroughStackState();
}

class _FadeThroughStackState extends State<FadeThroughStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
    value: 1,
  );
  int? _previous;

  @override
  void didUpdateWidget(FadeThroughStack old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _previous = old.index;
      _controller.duration = AppMotion.of(context, AppMotion.medium);
      _controller.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted) setState(() => _previous = null);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _layer(i, widget.children[i]),
      ],
    );
  }

  Widget _layer(int i, Widget child) {
    final current = i == widget.index;
    final leaving = i == _previous && !current;
    // The same widgets around each child every time, so no tab loses its
    // state when the selection changes.
    return Offstage(
      offstage: !current && !leaving,
      child: TickerMode(
        enabled: current,
        child: IgnorePointer(
          ignoring: !current,
          child: FadeTransition(
            opacity: current
                ? _controller.drive(CurveTween(curve: _throughIn))
                : leaving
                ? _controller.drive(
                    Tween<double>(
                      begin: 1,
                      end: 0,
                    ).chain(CurveTween(curve: _throughOut)),
                  )
                : kAlwaysCompleteAnimation,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A list item that fades in and rises [AppMotion.shift] / 3 when its list
/// first appears, [AppMotion.stagger] after the item before it (the first
/// eight items; later ones come with the eighth). With [enabled] false (an
/// item scrolled into view later) or reduced motion, it is simply there.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.enabled = true,
  });

  final int index;
  final bool enabled;
  final Widget child;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _progress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || !widget.enabled || AppMotion.reduced(context)) {
      return;
    }
    final delay = AppMotion.stagger * widget.index.clamp(0, 7);
    final total = delay + AppMotion.medium;
    final controller = AnimationController(vsync: this, duration: total);
    _controller = controller;
    _progress = CurvedAnimation(
      parent: controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: AppMotion.enter,
      ),
    );
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    if (progress == null) return widget.child;
    return AnimatedBuilder(
      animation: progress,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: Offset(0, AppMotion.shift / 3 * (1 - progress.value)),
          child: child,
        ),
      ),
    );
  }
}

/// A light haptic tick after a primary action succeeded (signed in,
/// published, request sent).
void successHaptic() => HapticFeedback.lightImpact();
