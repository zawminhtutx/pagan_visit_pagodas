import 'dart:async';

import 'package:flutter/material.dart';

import 'package:bagan_pilgrimage/models/travel_post.dart';

class ItinerarySlideDeck extends StatefulWidget {
  const ItinerarySlideDeck({
    super.key,
    required this.stops,
    this.height = 176,
    this.autoPlay = true,
  });

  final List<ItineraryStop> stops;
  final double height;
  final bool autoPlay;

  @override
  State<ItinerarySlideDeck> createState() => _ItinerarySlideDeckState();
}

class _ItinerarySlideDeckState extends State<ItinerarySlideDeck> {
  late final PageController _controller;
  Timer? _timer;
  int _page = 0;

  List<ItineraryStop> get _stops => widget.stops.isEmpty
      ? const [ItineraryStop(id: 'empty', name: 'ခရီးစဉ်')]
      : widget.stops;

  @override
  void initState() {
    super.initState();
    _controller = PageController(viewportFraction: 0.86);
    _arm();
  }

  @override
  void didUpdateWidget(covariant ItinerarySlideDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stops.length != widget.stops.length) {
      _page = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
    _arm();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    if (!widget.autoPlay || _stops.length < 2) return;
    _timer = Timer.periodic(const Duration(milliseconds: 3200), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_page + 1) % _stops.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            itemCount: _stops.length,
            onPageChanged: (value) {
              setState(() => _page = value);
              _arm();
            },
            itemBuilder: (context, index) {
              final stop = _stops[index];
              return AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  var scale = 1.0;
                  var dx = 0.0;
                  if (_controller.hasClients &&
                      _controller.position.haveDimensions) {
                    final delta =
                        (_controller.page ?? _page.toDouble()) - index;
                    scale = (1 - delta.abs() * 0.08).clamp(0.9, 1.0);
                    dx = delta * 18;
                  }
                  return Transform.translate(
                    offset: Offset(dx, 0),
                    child: Transform.scale(scale: scale, child: child),
                  );
                },
                child: _ItineraryCard(
                  index: index,
                  total: _stops.length,
                  stop: stop,
                  color: theme.colorScheme.primary,
                ),
              );
            },
          ),
        ),
        if (_stops.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _stops.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: i == _page ? 18 : 6,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? theme.colorScheme.primary
                        : theme.colorScheme.primary.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ItineraryCard extends StatelessWidget {
  const _ItineraryCard({
    required this.index,
    required this.total,
    required this.stop,
    required this.color,
  });

  final int index;
  final int total;
  final ItineraryStop stop;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color,
              Color.lerp(color, Colors.black, 0.28) ?? color,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'STOP ${index + 1} / $total',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.white70,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                stop.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (stop.subtitle.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  stop.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
