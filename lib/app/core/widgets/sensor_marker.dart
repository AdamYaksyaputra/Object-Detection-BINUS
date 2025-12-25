import 'package:flutter/material.dart';

/// Pulsating marker widget for triggered sensors
class PulsatingMarker extends StatefulWidget {
  final Color color;
  final double size;
  final String tooltip;

  const PulsatingMarker({
    Key? key,
    required this.color,
    required this.size,
    required this.tooltip,
  }) : super(key: key);

  @override
  State<PulsatingMarker> createState() => _PulsatingMarkerState();
}

class _PulsatingMarkerState extends State<PulsatingMarker>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.4).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    _opacityAnimation = Tween<double>(begin: 0.7, end: 0.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: SizedBox(
        width: widget.size + 30,
        height: widget.size + 30,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Animated pulse ring
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Transform.scale(
                  scale: _scaleAnimation.value,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.color.withOpacity(_opacityAnimation.value),
                    ),
                  ),
                );
              },
            ),
            // Static icon on top
            Icon(
              Icons.location_pin,
              color: widget.color,
              size: widget.size,
            ),
          ],
        ),
      ),
    );
  }
}

/// Static marker widget for non-triggered sensors
class StaticMarker extends StatelessWidget {
  final Color color;
  final Color glowColor;
  final double size;
  final String tooltip;
  final bool hasGlow;

  const StaticMarker({
    Key? key,
    required this.color,
    required this.glowColor,
    required this.size,
    required this.tooltip,
    this.hasGlow = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: hasGlow
              ? [
                  BoxShadow(
                    color: glowColor,
                    blurRadius: 12,
                    spreadRadius: 4,
                  ),
                ]
              : null,
        ),
        child: Icon(
          Icons.location_pin,
          color: color,
          size: size,
        ),
      ),
    );
  }
}
