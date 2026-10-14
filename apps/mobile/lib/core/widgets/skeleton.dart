import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Loading placeholder wrapper: a soft light band sweeps left to right over
/// the skeleton shapes in [child] (`docs/DESIGN.md` §5, "Skeleton cards in the
/// card shape").
///
/// One controller per skeleton. With "Remove animations" on, the shapes stay
/// flat and nothing ticks. The shapes are hidden from accessibility; when
/// [semanticsLabel] is given the whole skeleton announces as that one label.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child, this.semanticsLabel});

  final Widget child;
  final String? semanticsLabel;

  /// One sweep, edge to edge.
  static const period = Duration(milliseconds: 1400);

  /// Width of the light band, as a fraction of the skeleton's width.
  static const bandFraction = 0.4;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Shimmer.period,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.isReduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (AppMotion.isReduced(context)) {
      body = widget.child;
    } else {
      final band = Theme.of(
        context,
      ).colorScheme.surface.withValues(alpha: 0.55);
      final gradient = LinearGradient(
        colors: [band.withValues(alpha: 0), band, band.withValues(alpha: 0)],
        stops: const [0, 0.5, 1],
      );
      body = RepaintBoundary(
        child: AnimatedBuilder(
          key: const Key('shimmer-sweep'),
          animation: _controller,
          child: widget.child,
          builder: (context, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (bounds) {
              final width = bounds.width * Shimmer.bandFraction;
              final left = -width + (bounds.width + width) * _controller.value;
              return gradient.createShader(
                Rect.fromLTWH(left, 0, width, bounds.height),
              );
            },
            child: child,
          ),
        ),
      );
    }
    final label = widget.semanticsLabel;
    return Semantics(
      label: label,
      container: label != null,
      excludeSemantics: true,
      child: body,
    );
  }
}

Color _fill(BuildContext context, bool strong) {
  final scheme = Theme.of(context).colorScheme;
  return strong ? scheme.surfaceContainerHigh : scheme.surfaceContainer;
}

/// A rounded block of placeholder. [strong] uses a darker fill for shapes that
/// sit on a tinted surface (a `surfaceContainerLow` row) instead of white.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppSpacing.radiusSm,
    this.strong = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _fill(context, strong),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// A pill-shaped line of placeholder with a fixed [height].
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({
    super.key,
    this.width,
    this.height = 12,
    this.strong = false,
  });

  final double? width;
  final double height;
  final bool strong;

  @override
  Widget build(BuildContext context) => SkeletonBox(
    width: width,
    height: height,
    radius: height / 2,
    strong: strong,
  );
}

class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, required this.size, this.strong = false});

  final double size;
  final bool strong;

  @override
  Widget build(BuildContext context) =>
      SkeletonBox(width: size, height: size, radius: size / 2, strong: strong);
}

/// A pill standing in for one line of text in [style]. It takes the height
/// of a real line, so it grows with the text scale and the skeleton matches
/// the loaded card.
class SkeletonText extends StatelessWidget {
  const SkeletonText({
    super.key,
    required this.style,
    this.width,
    this.strong = false,
  });

  final TextStyle style;
  final double? width;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Stack(
        children: [
          // Invisible: only here to take the height of a real line.
          ExcludeSemantics(
            child: Opacity(
              opacity: 0,
              child: Text('M', style: style, maxLines: 1),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: (style.fontSize ?? 14) * 0.15,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _fill(context, strong),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
