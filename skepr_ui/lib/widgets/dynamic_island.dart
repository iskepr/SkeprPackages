import "dart:async";
import "dart:math" as math;
import "dart:ui" as ui;

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter/physics.dart";
import "package:flutter/rendering.dart";
import "package:flutter/scheduler.dart";
import "package:flutter/services.dart";
import "package:skepr_ui/skepr_ui.dart";

/// Controls whether a [DynamicIsland] is expanded.
///
/// Pass one to [DynamicIsland.controller] to drive the island from the page,
/// or read the island's own controller from its content with
/// [DynamicIsland.of].
class DynamicIslandController extends ChangeNotifier {
  bool _isExpanded = false;

  bool get isExpanded => _isExpanded;

  void expand() => _set(true);

  void collapse() => _set(false);

  void toggle() => _set(!_isExpanded);

  void _set(bool value) {
    if (_isExpanded == value) return;
    _isExpanded = value;
    notifyListeners();
  }
}

/// A unified header island inspired by the iOS Dynamic Island.
///
/// Shows [compact] as a pill. Tapping it expands the island smoothly to the
/// full available width and reveals [expanded]. It collapses when tapping
/// outside, after [autoCollapseAfter] of inactivity, or programmatically.
///
/// [isLoading] plays the [loadingStyle] animation in [loadingColor] (the
/// theme primary color by default). Its ticker stops when not loading, and it
/// becomes static when the platform asks to reduce motion.
///
/// For a recording indicator, for example:
/// `isLoading: true, loadingColor: context.error,`
/// `loadingStyle: DynamicIslandLoadingStyle.wave`.
class DynamicIsland extends StatefulWidget {
  const DynamicIsland({
    super.key,
    required this.compact,
    this.expanded,
    this.isLoading = false,
    this.loadingStyle = DynamicIslandLoadingStyle.sweep,
    this.loadingColor,
    this.controller,
    this.autoCollapseAfter = const Duration(seconds: 8),
    this.maxExpandedHeight,
    this.maxExpandedWidth = 560,
    this.onExpansionChanged,
    this.trackPresence = true,
  });

  final Widget compact;
  final Widget? expanded;
  final bool isLoading;
  final DynamicIslandLoadingStyle loadingStyle;
  final Color? loadingColor;
  final DynamicIslandController? controller;
  final Duration? autoCollapseAfter;
  final double? maxExpandedHeight;

  /// Widest the opened island grows. Where the space is narrower than this
  /// (phones) it opens to the full width; on larger screens it opens only as
  /// wide as its content needs, up to this limit.
  final double maxExpandedWidth;
  final ValueChanged<bool>? onExpansionChanged;

  /// Whether this island counts as the current page's island. Set to false
  /// for the fallback notification island so it does not count itself.
  final bool trackPresence;

  /// App-wide activity (network requests, for example). While it is true
  /// every island plays the default loading animation, even when its own
  /// [isLoading] is false, so all loading shows in one place.
  static ValueListenable<bool>? activity;

  /// Number of islands on the currently visible route.
  static final ValueNotifier<int> _activeIslands = ValueNotifier(0);

  /// The controller of the closest enclosing island, or null.
  static DynamicIslandController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_DynamicIslandScope>()?.controller;

  /// The controller of the closest enclosing island.
  static DynamicIslandController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, "No DynamicIsland found in context");
    return controller!;
  }

  @override
  State<DynamicIsland> createState() => _DynamicIslandState();
}

/// Animation styles the island plays while [DynamicIsland.isLoading].
enum DynamicIslandLoadingStyle {
  /// A light running around the border, with a soft band sweeping across.
  sweep(Duration(milliseconds: 1800)),

  /// A breathing glow on the border.
  pulse(Duration(milliseconds: 1400)),

  /// A breathing glow plus a live waveform before the compact content.
  wave(Duration(milliseconds: 1400));

  const DynamicIslandLoadingStyle(this.period);

  /// Length of one animation cycle.
  final Duration period;
}

class _DynamicIslandState extends State<DynamicIsland>
    with TickerProviderStateMixin {
  // Liquid motion: on open the width stretches out first and firmly, then the
  // height pours in on a softer, less damped spring and wobbles as it
  // settles. On close the height drains first and the width follows.
  static final SpringDescription _openWidthSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 520, ratio: 0.86);
  static final SpringDescription _openHeightSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 240, ratio: 0.58);
  static final SpringDescription _closeWidthSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 380, ratio: 0.95);
  static final SpringDescription _closeHeightSpring =
      SpringDescription.withDampingRatio(mass: 1, stiffness: 640, ratio: 1);

  // Same radius as MyMaterial's default, so the opened island lines up with
  // the corners of the header buttons it covers.
  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(kSmallBorderRadius),
  );

  late final AnimationController _width = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _height = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _effects = AnimationController(vsync: this);

  DynamicIslandController? _internalController;
  Listenable? _collapseSignal;
  Timer? _idleTimer;
  bool _showExpanded = false;
  bool _reduceMotion = false;
  bool _activityRebuildScheduled = false;
  bool _routeIsCurrent = true;
  bool _presenceRegistered = false;

  DynamicIslandController get _controller =>
      widget.controller ?? (_internalController ??= DynamicIslandController());

  DynamicIslandLoadingStyle? get _activeStyle {
    if (widget.isLoading) return widget.loadingStyle;
    return DynamicIsland.activity?.value == true
        ? DynamicIslandLoadingStyle.sweep
        : null;
  }

  bool get _canExpand => widget.expanded != null;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    DynamicIsland.activity?.addListener(_onActivityChanged);
  }

  void _onActivityChanged() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_activityRebuildScheduled) return;
      _activityRebuildScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _activityRebuildScheduled = false;
        if (!mounted) return;
        setState(_syncEffects);
      });
      return;
    }
    setState(_syncEffects);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncEffects();

    _routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _syncPresence();

    final signal = DynamicIslandCollapseScope.maybeOf(context);
    if (signal != _collapseSignal) {
      _collapseSignal?.removeListener(_onCollapseSignal);
      _collapseSignal = signal?..addListener(_onCollapseSignal);
    }
  }

  void _syncPresence() {
    final active = widget.trackPresence && _routeIsCurrent;
    if (active == _presenceRegistered) return;
    _presenceRegistered = active;
    _changeActiveIslands(active ? 1 : -1);
  }

  void _changeActiveIslands(int delta) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        DynamicIsland._activeIslands.value += delta;
      });
      return;
    }
    DynamicIsland._activeIslands.value += delta;
  }

  @override
  void didUpdateWidget(covariant DynamicIsland oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _internalController)?.removeListener(
        _onControllerChanged,
      );
      _controller.addListener(_onControllerChanged);
      _syncExpansion(_controller.isExpanded && _canExpand);
    }
    if (!_canExpand && _controller.isExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.collapse();
      });
    }
    if (oldWidget.trackPresence != widget.trackPresence) _syncPresence();
    _syncEffects();
  }

  @override
  void dispose() {
    if (_presenceRegistered) {
      _presenceRegistered = false;
      _changeActiveIslands(-1);
    }
    _idleTimer?.cancel();
    DynamicIsland.activity?.removeListener(_onActivityChanged);
    _collapseSignal?.removeListener(_onCollapseSignal);
    (widget.controller ?? _internalController)?.removeListener(
      _onControllerChanged,
    );
    _internalController?.dispose();
    _width.dispose();
    _height.dispose();
    _effects.dispose();
    super.dispose();
  }

  // Expansion

  void _onControllerChanged() {
    final expand = _controller.isExpanded && _canExpand;
    if (expand) unawaited(HapticFeedback.lightImpact());
    _syncExpansion(expand);
    widget.onExpansionChanged?.call(expand);
  }

  void _syncExpansion(bool expand) {
    if (expand) {
      if (!_showExpanded) setState(() => _showExpanded = true);
      _restartIdleTimer();
    } else {
      _idleTimer?.cancel();
    }
    _animateTo(expand ? 1 : 0);
  }

  void _animateTo(double target) {
    if (_reduceMotion) {
      _width.value = target;
      _height.value = target;
      _onSettled();
      return;
    }
    final opening = target > 0;
    _spring(_width, opening ? _openWidthSpring : _closeWidthSpring, target);
    _spring(_height, opening ? _openHeightSpring : _closeHeightSpring, target);
  }

  void _spring(
    AnimationController controller,
    SpringDescription spring,
    double target,
  ) {
    final simulation = SpringSimulation(
      spring,
      controller.value,
      target,
      controller.velocity,
      snapToEnd: true,
    );
    controller.animateWith(simulation).whenCompleteOrCancel(_onSettled);
  }

  void _onSettled() {
    if (!mounted || _controller.isExpanded) return;
    if (_width.isAnimating || _height.isAnimating) return;
    if (_showExpanded) setState(() => _showExpanded = false);
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    final delay = widget.autoCollapseAfter;
    if (delay == null || !_controller.isExpanded) return;
    _idleTimer = Timer(delay, _controller.collapse);
  }

  void _onCollapseSignal() {
    if (_controller.isExpanded) _controller.collapse();
  }

  void _onTapOutside(PointerDownEvent event) {
    if (_controller.isExpanded) _controller.collapse();
  }

  // Effects

  void _syncEffects() {
    final style = _activeStyle;
    if (style == null || _reduceMotion) {
      if (_effects.isAnimating) _effects.stop();
      if (_reduceMotion) _effects.value = 0.25;
      return;
    }
    final period = style.period;
    if (_effects.duration != period) {
      _effects.duration = period;
      if (_effects.isAnimating) _effects.repeat();
    }
    if (!_effects.isAnimating) _effects.repeat();
  }

  // Build

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<IslandNotice?>(
      valueListenable: islandNotice,
      builder: (context, notice, _) =>
          _buildIsland(context, _routeIsCurrent ? notice : null),
    );
  }

  Widget _buildIsland(BuildContext context, IslandNotice? notice) {
    final style = _activeStyle;
    final loadingColor = widget.loadingColor ?? context.primary;
    final textColor = context.text;
    final textStyle = DefaultTextStyle.of(
      context,
    ).style.copyWith(color: textColor);
    final iconTheme = IconThemeData(color: textColor);

    Widget compact = DefaultTextStyle(
      style: textStyle,
      maxLines: 1,
      softWrap: false,
      // Pages keep their summaries short; if one is still too long the end
      // fades out instead of showing an ellipsis.
      overflow: TextOverflow.fade,
      child: IconTheme.merge(
        data: iconTheme,
        child: notice == null
            ? widget.compact
            : _IslandNoticeLabel(notice: notice),
      ),
    );
    if (style == DynamicIslandLoadingStyle.wave) {
      compact = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: kSmallPadding,
        children: [
          _LoadingWave(animation: _effects, color: loadingColor),
          Flexible(child: compact),
        ],
      );
    }

    final expanded = widget.expanded;
    final Widget? expandedChild = (expanded != null && _showExpanded)
        ? DefaultTextStyle(
            style: textStyle,
            child: IconTheme.merge(
              data: iconTheme,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      widget.maxExpandedHeight ??
                      MediaQuery.sizeOf(context).height * 0.55,
                ),
                child: SingleChildScrollView(primary: false, child: expanded),
              ),
            ),
          )
        : null;

    return _DynamicIslandScope(
      controller: _controller,
      child: TapRegion(
        onTapOutside: _onTapOutside,
        child: Listener(
          onPointerDown: (_) => _restartIdleTimer(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _canExpand ? _controller.expand : null,
            child: _IslandFrame(
              widthProgress: _width,
              heightProgress: _height,
              liquidContent: !_reduceMotion,
              padding: const EdgeInsets.symmetric(
                horizontal: kLargePadding,
                vertical: kMediumPadding,
              ),
              spacing: kMediumPadding,
              minCompactHeight: kMinInteractiveDimension,
              maxExpandedWidth: widget.maxExpandedWidth,
              borderRadius: _radius,
              background: _IslandBackground(
                style: style,
                effects: _effects,
                color: loadingColor,
                borderRadius: _radius,
              ),
              compact: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _canExpand ? _controller.toggle : null,
                child: compact,
              ),
              expanded: expandedChild,
            ),
          ),
        ),
      ),
    );
  }
}

/// Fires to collapse every expanded island under a [DynamicIslandCollapseScope].
class DynamicIslandCollapseSignal extends ChangeNotifier {
  void collapseAll() => notifyListeners();
}

/// Lets a host collapse the islands below it, for example when the page
/// scrolls. [NavPage] provides one and fires it on every user scroll.
class DynamicIslandCollapseScope extends InheritedWidget {
  const DynamicIslandCollapseScope({
    super.key,
    required this.signal,
    required super.child,
  });

  final DynamicIslandCollapseSignal signal;

  static Listenable? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<DynamicIslandCollapseScope>()
      ?.signal;

  @override
  bool updateShouldNotify(DynamicIslandCollapseScope oldWidget) =>
      oldWidget.signal != signal;
}

class _DynamicIslandScope extends InheritedWidget {
  const _DynamicIslandScope({required this.controller, required super.child});

  final DynamicIslandController controller;

  @override
  bool updateShouldNotify(_DynamicIslandScope oldWidget) =>
      oldWidget.controller != controller;
}

// Shared compact and expanded content

/// The usual compact content: an icon, a one-line label and optional
/// [trailing] widgets after it.
class DynamicIslandLabel extends StatelessWidget {
  const DynamicIslandLabel({
    super.key,
    required this.icon,
    required this.label,
    this.color,
    this.style,
    this.trailing = const [],
  });

  final IconData icon;
  final String label;

  /// Color of the icon only; the label keeps the island's text color.
  final Color? color;

  /// Merged into the default small label style.
  final TextStyle? style;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: kSmallPadding,
      children: [
        Icon(icon, size: kMediumFont, color: color),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: kSmallFont).merge(style),
          ),
        ),
        ...trailing,
      ],
    );
  }
}

/// Stacks the rows of expanded island content at full width.
class DynamicIslandDetails extends StatelessWidget {
  const DynamicIslandDetails({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

/// A label and value row for expanded island content, so every page shows
/// its details the same way. With [onTap] it becomes an action row.
class DynamicIslandRow extends StatelessWidget {
  const DynamicIslandRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.color,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = context.text.withValues(alpha: 0.7);
    final accent = color ?? (onTap != null ? context.text : muted);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: kSmallPadding),
      child: Row(
        spacing: kMediumPadding,
        children: [
          Icon(icon, size: kMediumFont, color: accent),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: kSmallFont,
                color: onTap != null ? accent : muted,
              ),
            ),
          ),
          if (value case final value?)
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: kSmallFont,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          if (onTap != null)
            Icon(
              LucideIcons.chevronLeft,
              size: kMediumFont,
              color: muted,
              textDirection: TextDirection.ltr,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

/// A small heading that separates groups inside expanded island content.
class DynamicIslandSectionTitle extends StatelessWidget {
  const DynamicIslandSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: kSmallPadding),
      child: Text(
        title,
        style: TextStyle(
          fontSize: kSoSmallFont,
          fontWeight: FontWeight.w600,
          color: context.text.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

// Background and effects

class _IslandBackground extends StatelessWidget {
  const _IslandBackground({
    required this.style,
    required this.effects,
    required this.color,
    required this.borderRadius,
  });

  final DynamicIslandLoadingStyle? style;
  final Animation<double> effects;
  final Color color;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        MyMaterial(borderRadius: borderRadius, child: const SizedBox.expand()),
        if (style case final style?)
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _IslandEffectPainter(
                  animation: effects,
                  style: style,
                  color: color,
                  radius: borderRadius.topLeft.x,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _IslandEffectPainter extends CustomPainter {
  _IslandEffectPainter({
    required this.animation,
    required this.style,
    required this.color,
    required this.radius,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final DynamicIslandLoadingStyle style;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1),
      Radius.circular(radius),
    );
    final value = animation.value;
    switch (style) {
      case DynamicIslandLoadingStyle.sweep:
        _paintSweep(canvas, rect, rrect, value);
      case DynamicIslandLoadingStyle.pulse:
      case DynamicIslandLoadingStyle.wave:
        _paintPulse(canvas, rrect, value);
    }
  }

  void _paintSweep(Canvas canvas, Rect rect, RRect rrect, double value) {
    final transparent = color.withValues(alpha: 0);
    final shader = SweepGradient(
      colors: [transparent, transparent, color, Colors.white, transparent],
      stops: const [0, 0.55, 0.82, 0.9, 1],
      transform: GradientRotation(value * 2 * math.pi),
    ).createShader(rect);

    canvas
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..shader = shader
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..shader = shader,
      );

    final bandWidth = rect.width * 0.35;
    final bandRect = Rect.fromLTWH(
      ui.lerpDouble(-bandWidth, rect.width, value)!,
      0,
      bandWidth,
      rect.height,
    );
    final band = LinearGradient(
      colors: [transparent, color.withValues(alpha: 0.14), transparent],
    ).createShader(bandRect);
    canvas
      ..save()
      ..clipRRect(rrect)
      ..drawRect(bandRect, Paint()..shader = band)
      ..restore();
  }

  void _paintPulse(Canvas canvas, RRect rrect, double value) {
    final pulse = 0.5 - 0.5 * math.cos(value * 2 * math.pi);
    canvas
      ..drawRRect(
        rrect,
        Paint()..color = color.withValues(alpha: 0.04 + 0.06 * pulse),
      )
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 + 4 * pulse
          ..color = color.withValues(alpha: 0.25 + 0.45 * pulse)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + 3 * pulse),
      )
      ..drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color.withValues(alpha: 0.55 + 0.45 * pulse),
      );
  }

  @override
  bool shouldRepaint(_IslandEffectPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.style != style ||
      oldDelegate.color != color ||
      oldDelegate.radius != radius;
}

class _LoadingWave extends StatelessWidget {
  const _LoadingWave({required this.animation, required this.color});

  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(18, 14),
        painter: _WavePainter(animation: animation, color: color),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({required this.animation, required this.color})
    : super(repaint: animation);

  static const int _bars = 4;
  static const double _barWidth = 2.6;

  final Animation<double> animation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final gap = (size.width - _bars * _barWidth) / (_bars - 1);
    final value = animation.value;
    for (var i = 0; i < _bars; i++) {
      final wave = 0.5 + 0.5 * math.sin(2 * math.pi * (value * 2 + i * 0.27));
      final height = size.height * (0.3 + 0.7 * wave);
      final x = i * (_barWidth + gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, (size.height - height) / 2, _barWidth, height),
          const Radius.circular(_barWidth),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.color != color;
}

// Layout

/// Layout facts a parent such as [Header] reads from an island to place it.
abstract interface class DynamicIslandRenderMetrics {
  /// Expansion progress clamped to 0..1.
  double get expansionProgress;

  /// Natural width of the collapsed island, padding included.
  double get compactExtent;

  /// Width the island wants when opened: its content's natural width,
  /// padding included, kept between a comfortable minimum and
  /// [DynamicIsland.maxExpandedWidth].
  double get expandedExtent;

  /// See [DynamicIsland.maxExpandedWidth].
  double get maxExpandedWidth;
}

/// Finds the island render object at [box] or below it through single-child
/// proxies (gesture detectors, tap regions, semantics).
DynamicIslandRenderMetrics? findDynamicIslandMetrics(RenderBox? box) {
  RenderObject? node = box;
  while (node != null) {
    if (node case final DynamicIslandRenderMetrics metrics) return metrics;
    node = node is RenderObjectWithChildMixin ? node.child : null;
  }
  return null;
}

enum _IslandSlot { background, compact, expanded }

class _IslandFrame
    extends SlottedMultiChildRenderObjectWidget<_IslandSlot, RenderBox> {
  const _IslandFrame({
    required this.widthProgress,
    required this.heightProgress,
    required this.liquidContent,
    required this.padding,
    required this.spacing,
    required this.minCompactHeight,
    required this.maxExpandedWidth,
    required this.borderRadius,
    required this.background,
    required this.compact,
    this.expanded,
  });

  final Animation<double> widthProgress;
  final Animation<double> heightProgress;
  final bool liquidContent;
  final EdgeInsets padding;
  final double spacing;
  final double minCompactHeight;
  final double maxExpandedWidth;
  final BorderRadius borderRadius;
  final Widget background;
  final Widget compact;
  final Widget? expanded;

  @override
  Iterable<_IslandSlot> get slots => _IslandSlot.values;

  @override
  Widget? childForSlot(_IslandSlot slot) => switch (slot) {
    _IslandSlot.background => background,
    _IslandSlot.compact => compact,
    _IslandSlot.expanded => expanded,
  };

  @override
  _RenderIslandFrame createRenderObject(BuildContext context) =>
      _RenderIslandFrame(
        widthProgress: widthProgress,
        heightProgress: heightProgress,
        liquidContent: liquidContent,
        padding: padding,
        spacing: spacing,
        minCompactHeight: minCompactHeight,
        maxExpandedWidth: maxExpandedWidth,
        borderRadius: borderRadius,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderIslandFrame renderObject,
  ) {
    renderObject
      ..widthProgress = widthProgress
      ..heightProgress = heightProgress
      ..liquidContent = liquidContent
      ..padding = padding
      ..spacing = spacing
      ..minCompactHeight = minCompactHeight
      ..maxExpandedWidth = maxExpandedWidth
      ..borderRadius = borderRadius;
  }
}

class _RenderIslandFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<_IslandSlot, RenderBox>
    implements DynamicIslandRenderMetrics {
  _RenderIslandFrame({
    required this._widthProgress,
    required this._heightProgress,
    required this._liquidContent,
    required this._padding,
    required this._spacing,
    required this._minCompactHeight,
    required this._maxExpandedWidth,
    required this._borderRadius,
  });

  final LayerHandle<ClipRRectLayer> _clipHandle = LayerHandle();
  final LayerHandle<OpacityLayer> _opacityHandle = LayerHandle();
  final LayerHandle<ImageFilterLayer> _blurHandle = LayerHandle();

  /// Caps the height bounce in pixels so tall panels do not slosh too far.
  static const double _maxBounce = 120;

  Animation<double> _widthProgress;
  set widthProgress(Animation<double> value) {
    if (identical(value, _widthProgress)) return;
    if (attached) _widthProgress.removeListener(markNeedsLayout);
    _widthProgress = value;
    if (attached) _widthProgress.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  Animation<double> _heightProgress;
  set heightProgress(Animation<double> value) {
    if (identical(value, _heightProgress)) return;
    if (attached) _heightProgress.removeListener(markNeedsLayout);
    _heightProgress = value;
    if (attached) _heightProgress.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  bool _liquidContent;
  set liquidContent(bool value) {
    if (value == _liquidContent) return;
    _liquidContent = value;
    markNeedsPaint();
  }

  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  double _minCompactHeight;
  set minCompactHeight(double value) {
    if (value == _minCompactHeight) return;
    _minCompactHeight = value;
    markNeedsLayout();
  }

  /// Opened islands are never narrower than this, so short content does not
  /// open into a cramped panel.
  static const double _minExpandedWidth = 300;

  double _maxExpandedWidth;
  @override
  double get maxExpandedWidth => _maxExpandedWidth;
  set maxExpandedWidth(double value) {
    if (value == _maxExpandedWidth) return;
    _maxExpandedWidth = value;
    markNeedsLayout();
  }

  BorderRadius _borderRadius;
  set borderRadius(BorderRadius value) {
    if (value == _borderRadius) return;
    _borderRadius = value;
    markNeedsPaint();
  }

  RenderBox? get _background => childForSlot(_IslandSlot.background);
  RenderBox? get _compact => childForSlot(_IslandSlot.compact);
  RenderBox? get _expanded => childForSlot(_IslandSlot.expanded);

  @override
  double get expansionProgress => _widthProgress.value.clamp(0.0, 1.0);

  @override
  double get compactExtent {
    final compact = _compact;
    final width = compact == null
        ? 0.0
        : compact.getMaxIntrinsicWidth(double.infinity);
    return width + _padding.horizontal;
  }

  // The details surface as the island fills with height.
  @override
  double get expandedExtent {
    final expanded = _expanded;
    final content = expanded == null
        ? 0.0
        : expanded.getMaxIntrinsicWidth(double.infinity) + _padding.horizontal;
    final upper = math.max(_minExpandedWidth, _maxExpandedWidth);
    return math.max(compactExtent, content.clamp(_minExpandedWidth, upper));
  }

  double get _contentOpacity => Curves.easeOut.transform(
    ((_heightProgress.value.clamp(0.0, 1.0) - 0.3) / 0.7).clamp(0.0, 1.0),
  );

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _widthProgress.addListener(markNeedsLayout);
    _heightProgress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _widthProgress.removeListener(markNeedsLayout);
    _heightProgress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void dispose() {
    _clipHandle.layer = null;
    _opacityHandle.layer = null;
    _blurHandle.layer = null;
    super.dispose();
  }

  @override
  bool get alwaysNeedsCompositing => _expanded != null;

  @override
  double computeMinIntrinsicWidth(double height) => compactExtent;

  @override
  double computeMaxIntrinsicWidth(double height) => compactExtent;

  @override
  double computeMinIntrinsicHeight(double width) => _compactHeightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _compactHeightFor(width);

  double _compactHeightFor(double width) {
    final inner = math.max(0.0, width - _padding.horizontal);
    final height = _compact?.getMaxIntrinsicHeight(inner) ?? 0.0;
    return math.max(height + _padding.vertical, _minCompactHeight);
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    final widthT = _widthProgress.value.clamp(0.0, 1.0);
    final heightT = math.max(_heightProgress.value, 0.0);

    final double width;
    if (constraints.hasTightWidth) {
      width = constraints.maxWidth;
    } else {
      final natural = compactExtent;
      final available = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : natural;
      final maxWidth = math.max(
        natural,
        available <= _maxExpandedWidth
            ? available
            : math.min(expandedExtent, available),
      );
      width = constraints.constrainWidth(
        ui.lerpDouble(math.min(natural, maxWidth), maxWidth, widthT)!,
      );
    }
    final innerWidth = math.max(0.0, width - _padding.horizontal);

    final compact = _compact;
    var compactSize = Size.zero;
    if (compact != null) {
      compact.layout(
        BoxConstraints(maxWidth: innerWidth),
        parentUsesSize: true,
      );
      compactSize = compact.size;
    }
    final compactBox = math.max(
      compactSize.height,
      _minCompactHeight - _padding.vertical,
    );

    final expanded = _expanded;
    var reveal = 0.0;
    if (expanded != null) {
      expanded.layout(
        BoxConstraints.tightFor(width: innerWidth),
        parentUsesSize: true,
      );
      final full = _spacing + expanded.size.height;
      reveal = heightT <= 1
          ? full * heightT
          : full + (heightT - 1) * math.min(full, _maxBounce);
    }

    size = constraints.constrain(
      Size(width, _padding.vertical + compactBox + reveal),
    );

    final background = _background;
    if (background != null) {
      background.layout(BoxConstraints.tight(size));
      _place(background, Offset.zero);
    }
    _place(
      compact,
      Offset(
        _padding.left + (innerWidth - compactSize.width) / 2,
        _padding.top + (compactBox - compactSize.height) / 2,
      ),
    );
    _place(
      expanded,
      Offset(_padding.left, _padding.top + compactBox + _spacing),
    );
  }

  void _place(RenderBox? child, Offset offset) {
    if (child == null) return;
    (child.parentData! as BoxParentData).offset = offset;
  }

  Offset _offsetOf(RenderBox child) =>
      (child.parentData! as BoxParentData).offset;

  @override
  void paint(PaintingContext context, Offset offset) {
    final background = _background;
    if (background != null) {
      context.paintChild(background, offset + _offsetOf(background));
    }
    if (_expanded == null) {
      _clipHandle.layer = null;
      _opacityHandle.layer = null;
      final compact = _compact;
      if (compact != null) {
        context.paintChild(compact, offset + _offsetOf(compact));
      }
      return;
    }
    final bounds = Offset.zero & size;
    _clipHandle.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      bounds,
      _borderRadius.toRRect(bounds),
      _paintContent,
      oldLayer: _clipHandle.layer,
    );
  }

  void _paintContent(PaintingContext context, Offset offset) {
    final compact = _compact;
    if (compact != null) {
      context.paintChild(compact, offset + _offsetOf(compact));
    }
    final expanded = _expanded;
    if (expanded == null) return;
    final opacity = _contentOpacity;
    final alpha = (opacity * 255).round();
    if (alpha == 0) {
      _opacityHandle.layer = null;
      _blurHandle.layer = null;
      return;
    }
    // Like something rising through water: the details lift into place and
    // go from blurred to sharp as they fade in.
    final submerged = _liquidContent ? 1 - opacity : 0.0;
    final lift = Offset(0, 12 * submerged);
    final sigma = 6 * submerged;
    _opacityHandle.layer = context.pushOpacity(offset, alpha, (
      context,
      offset,
    ) {
      final childOffset = offset + _offsetOf(expanded) + lift;
      if (sigma < 0.1) {
        _blurHandle.layer = null;
        context.paintChild(expanded, childOffset);
        return;
      }
      final layer = _blurHandle.layer ??= ImageFilterLayer();
      layer.imageFilter = ui.ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: TileMode.decal,
      );
      context.pushLayer(
        layer,
        (context, offset) => context.paintChild(expanded, offset),
        childOffset,
      );
    }, oldLayer: _opacityHandle.layer);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool hit(RenderBox? child) {
      if (child == null) return false;
      return result.addWithPaintOffset(
        offset: _offsetOf(child),
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
    }

    final expanded = _expanded;
    if (expanded != null && _contentOpacity > 0 && hit(expanded)) return true;
    return hit(_compact) || hit(_background);
  }
}

class _IslandNoticeLabel extends StatelessWidget {
  const _IslandNoticeLabel({required this.notice});

  final IslandNotice notice;

  @override
  Widget build(BuildContext context) {
    final color = switch (notice.type) {
      MessageType.error => context.error,
      MessageType.success => context.success,
      MessageType.warning => context.warning,
      MessageType.info => context.text,
    };
    final icon =
        notice.icon ??
        switch (notice.type) {
          MessageType.error => LucideIcons.circleX,
          MessageType.success => LucideIcons.circleCheck,
          MessageType.warning => LucideIcons.alertTriangle,
          MessageType.info => LucideIcons.info,
        };
    return DynamicIslandLabel(icon: icon, label: notice.message, color: color);
  }
}

/// Renders notices in a floating island when the current page has no island
/// of its own. Pages with an island show the notice inside that island.
class IslandNotificationOverlay extends StatefulWidget {
  const IslandNotificationOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<IslandNotificationOverlay> createState() =>
      _IslandNotificationOverlayState();
}

class _IslandNotificationOverlayState extends State<IslandNotificationOverlay> {
  @override
  void dispose() {
    hideMessage();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statusBarHeight = MediaQuery.of(context).padding.top;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge([
                islandNotice,
                DynamicIsland._activeIslands,
              ]),
              builder: (context, _) {
                final showFallback =
                    islandNotice.value != null &&
                    DynamicIsland._activeIslands.value == 0;
                if (!showFallback) return const SizedBox.shrink();
                return SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: statusBarHeight == 0
                          ? kDefaultPadding
                          : kSmallPadding,
                      horizontal: kDefaultPadding,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: const Material(
                          type: MaterialType.transparency,
                          child: DynamicIsland(
                            compact: SizedBox.shrink(),
                            trackPresence: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
