import "dart:math" as math;

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:skepr_ui/widgets/loading.dart";

class PullRefreshWrapper extends StatefulWidget {
  const PullRefreshWrapper({
    super.key,
    required this.topOffset,
    required this.onRefresh,
    required this.builder,
  });

  final double topOffset;
  final Future<void> Function() onRefresh;
  final Widget Function(ScrollController controller) builder;

  @override
  State<PullRefreshWrapper> createState() => _PullRefreshWrapperState();
}

class _PullRefreshWrapperState extends State<PullRefreshWrapper>
    with SingleTickerProviderStateMixin {
  static const double _triggerOffset = 72.0;
  static const double _holdOffset = 58.0;
  static const double _maxPullOffset = 110.0;
  static const double _dampingFactor = 135.0;

  late final ScrollController _scrollController;
  late final AnimationController _settleController;

  bool _isPulling = false;
  bool _isRefreshing = false;
  double _rawPull = 0.0;
  double _pullOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _settleController.dispose();
    super.dispose();
  }

  void _updatePullOffset() {
    final next = _maxPullOffset * (1.0 - math.exp(-_rawPull / _dampingFactor));
    if (_pullOffset < _triggerOffset && next >= _triggerOffset) {
      HapticFeedback.selectionClick();
    }
    setState(() => _pullOffset = next);
  }

  Future<void> _animateTo(double target) async {
    final begin = _pullOffset;
    final animation = CurvedAnimation(
      parent: _settleController,
      curve: Curves.easeOutCubic,
    );

    void listener() {
      if (!mounted) return;
      setState(() => _pullOffset = begin + (target - begin) * animation.value);
    }

    animation.addListener(listener);
    try {
      await _settleController.forward(from: 0.0);
    } finally {
      animation.removeListener(listener);
    }
  }

  Future<void> _onRelease() async {
    if (!_isPulling) return;
    _isPulling = false;

    if (_pullOffset >= _triggerOffset) {
      setState(() => _isRefreshing = true);
      await _animateTo(_holdOffset);

      try {
        await Future.wait<void>([
          widget.onRefresh(),
          Future<void>.delayed(const Duration(milliseconds: 400)),
        ]);
      } finally {
        if (mounted) {
          await _animateTo(0.0);
          if (mounted) {
            setState(() {
              _isRefreshing = false;
              _rawPull = 0.0;
            });
          }
        }
      }
    } else {
      _rawPull = 0.0;
      await _animateTo(0.0);
    }
  }

  bool _handleScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        _isRefreshing) {
      return false;
    }

    if (notification is OverscrollNotification &&
        notification.overscroll < 0 &&
        notification.dragDetails != null) {
      if (_settleController.isAnimating) {
        _settleController.stop();
        final ratio = (1.0 - (_pullOffset / _maxPullOffset)).clamp(0.01, 1.0);
        _rawPull = -_dampingFactor * math.log(ratio);
      }
      _isPulling = true;
      _rawPull += -notification.overscroll;
      _updatePullOffset();
    } else if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0.0;
      if (_isPulling && _rawPull > 0 && delta > 0) {
        _rawPull = math.max(0.0, _rawPull - delta);
        _updatePullOffset();
        if (_scrollController.hasClients && _scrollController.offset > 0) {
          _scrollController.jumpTo(0);
        }
        if (_rawPull == 0.0) _isPulling = false;
      }
    } else if (notification is ScrollEndNotification && _isPulling) {
      _onRelease();
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    // final progress = (_pullOffset / _triggerOffset).clamp(0.0, 1.0);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: NotificationListener<ScrollNotification>(
        onNotification: _handleScroll,
        child: Stack(
          children: [
            Transform.translate(
              offset: Offset(0, _pullOffset),
              child: widget.builder(_scrollController),
            ),
            if (_pullOffset > 1.0)
              Positioned(
                top: widget.topOffset + (_pullOffset - 26) / 2,
                left: 0,
                right: 0,
                child: const IgnorePointer(child: Center(child: Loading())),
              ),
          ],
        ),
      ),
    );
  }
}
