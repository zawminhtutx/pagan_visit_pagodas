import 'package:flutter/material.dart';

class PagodaMapPin extends StatelessWidget {
  const PagodaMapPin({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    required this.onTap,
    this.onLongPress,
    this.order,
  });
  final String name;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  /// Optional long-press (e.g. open the photo drawer where tap
  /// already means select, as in the custom-trip map picker).
  final VoidCallback? onLongPress;

  /// Priority/order number on a planned route (1 = go first).
  /// Shown as a badge so the traveller can see the suggested
  /// sequence; following it is still their choice.
  final int? order;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(11),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 6, 2),
          child: Row(
            children: [
              if (order != null) ...[
                Container(
                  width: 15,
                  height: 15,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFF1A73E8),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$order',
                    style: const TextStyle(
                      fontSize: 9,
                      height: 1,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 3),
              ],
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    height: 1.1,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
