import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';

/// Shared iOS / Apple-inspired motion tokens.
///
/// Follows non-linear spring/expo curves with crisp exits (roughly half the
/// entrance duration), capped subtle overshoot, and automatic reduced-motion
/// handling via [MediaQuery.disableAnimationsOf].
class IosMotion {
  const IosMotion._();

  static const Curve outExpo = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve outQuint = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve settle = Cubic(0.32, 0.72, 0.0, 1.0); // iOS sheet curve
  static const Curve exitCubic = Cubic(0.32, 0.0, 0.67, 0.0);

  static const Duration pressIn = Duration(milliseconds: 110);
  static const Duration pressOut = Duration(milliseconds: 240);
  static const Duration entrance = Duration(milliseconds: 420);
  static const Duration quick = Duration(milliseconds: 220);
  static const Duration tabSwitch = Duration(milliseconds: 260);
  static const Duration staggerStep = Duration(milliseconds: 45);
}

/// Tactile iPhone-style spring press feedback (scale + slight opacity dip).
class IosPressable extends StatefulWidget {
  const IosPressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.968,
    this.pressedOpacity = 0.92,
    this.haptic = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final double pressedOpacity;
  final bool haptic;

  @override
  State<IosPressable> createState() => _IosPressableState();
}

class _IosPressableState extends State<IosPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (widget.onTap == null) {
      return widget.child;
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (widget.haptic) {
            HapticFeedback.lightImpact();
          }
          widget.onTap?.call();
        },
        child: AnimatedScale(
          scale: (!disableAnimations && _pressed) ? widget.pressedScale : 1.0,
          duration: _pressed ? IosMotion.pressIn : IosMotion.pressOut,
          curve: _pressed ? Curves.easeOut : IosMotion.outExpo,
          child: AnimatedOpacity(
            opacity:
                (!disableAnimations && _pressed) ? widget.pressedOpacity : 1.0,
            duration: _pressed ? IosMotion.pressIn : IosMotion.pressOut,
            curve: Curves.easeOut,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Sequential staggered fade + upward settle inspired by iOS App Store cards.
///
/// Fires once on mount; stagger delay caps at [maxStaggerIndex] so lower items
/// in long lists never feel sluggish.
class IosStaggeredEntrance extends StatefulWidget {
  const IosStaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.maxStaggerIndex = 6,
    this.offsetY = 16,
  });

  final Widget child;
  final int index;
  final int maxStaggerIndex;
  final double offsetY;

  @override
  State<IosStaggeredEntrance> createState() => _IosStaggeredEntranceState();
}

class _IosStaggeredEntranceState extends State<IosStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: IosMotion.entrance,
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: IosMotion.outExpo,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.offsetY / 100),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }

    final clampedIndex = widget.index.clamp(0, widget.maxStaggerIndex);
    final delay = IosMotion.staggerStep * clampedIndex;
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(delay, () {
        if (mounted) {
          _controller.forward();
        }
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
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}

/// Subtle iOS-style segmented control with a sliding white thumb indicator.
class IosSegmentedPill extends StatelessWidget {
  const IosSegmentedPill({
    super.key,
    required this.selectedIndex,
    required this.labels,
    required this.onChanged,
    this.itemKeys,
  });

  final int selectedIndex;
  final List<String> labels;
  final ValueChanged<int> onChanged;
  final List<Key?>? itemKeys;

  @override
  Widget build(BuildContext context) {
    final count = labels.length;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final alignmentX = count <= 1 ? 0.0 : -1.0 + (2.0 * selectedIndex / (count - 1));

    return Container(
      height: 50,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: AppColors.outlineVariant, width: 0.5),
      ),
      child: Stack(
        children: <Widget>[
          AnimatedAlign(
            alignment: Alignment(alignmentX, 0),
            duration: disableAnimations ? Duration.zero : IosMotion.tabSwitch,
            curve: IosMotion.outQuint,
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppRadii.md - 3),
                  border: Border.all(
                    color: AppColors.outlineVariant.withValues(alpha: 0.7),
                    width: 0.5,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: List<Widget>.generate(count, (index) {
              final selected = index == selectedIndex;
              final key = (itemKeys != null && index < itemKeys!.length)
                  ? itemKeys![index]
                  : null;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: labels[index],
                  child: GestureDetector(
                    key: key,
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (!selected) {
                        HapticFeedback.selectionClick();
                        onChanged(index);
                      }
                    },
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: disableAnimations
                            ? Duration.zero
                            : IosMotion.quick,
                        curve: IosMotion.outQuint,
                        style: (Theme.of(context).textTheme.labelMedium ??
                                const TextStyle(fontSize: 13))
                            .copyWith(
                          color: selected
                              ? AppColors.onSurface
                              : AppColors.onSurfaceVariant,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                        child: Text(
                          labels[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Global iOS-like bouncing scroll behavior applied across the entire app.
class IosScrollBehavior extends MaterialScrollBehavior {
  const IosScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}
