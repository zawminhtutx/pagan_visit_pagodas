import 'package:flutter/material.dart';

enum TransportMode {
  car(
    'car',
    'ကား',
    Icons.directions_car,
    pauseSpeedMps: 1.2,
    pauseAfter: Duration(seconds: 20),
    resumeSpeedMps: 2.0,
  ),
  motorcycle(
    'motorcycle',
    'ဆိုင်ကယ်',
    Icons.two_wheeler,
    pauseSpeedMps: 1.0,
    pauseAfter: Duration(seconds: 15),
    resumeSpeedMps: 1.6,
  ),
  bicycle(
    'bicycle',
    'စက်ဘီး',
    Icons.directions_bike,
    pauseSpeedMps: 0.6,
    pauseAfter: Duration(seconds: 12),
    resumeSpeedMps: 0.9,
  ),
  walk(
    'walk',
    'လမ်းလျှောက်',
    Icons.directions_walk,
    pauseSpeedMps: 0.35,
    pauseAfter: Duration(seconds: 10),
    resumeSpeedMps: 0.5,
  ),
  bus(
    'bus',
    'ဘတ်စကား',
    Icons.directions_bus,
    pauseSpeedMps: 1.2,
    pauseAfter: Duration(seconds: 20),
    resumeSpeedMps: 2.0,
  ),
  eBike(
    'eBike',
    'လျှပ်စစ်ဆိုင်ကယ်',
    Icons.electric_moped,
    pauseSpeedMps: 0.8,
    pauseAfter: Duration(seconds: 12),
    resumeSpeedMps: 1.2,
  );

  const TransportMode(
    this.id,
    this.label,
    this.icon, {
    required this.pauseSpeedMps,
    required this.pauseAfter,
    required this.resumeSpeedMps,
  });

  final String id;
  final String label;
  final IconData icon;
  final double pauseSpeedMps;
  final Duration pauseAfter;
  final double resumeSpeedMps;

  static TransportMode fromId(String? id) {
    for (final mode in TransportMode.values) {
      if (mode.id == id) return mode;
    }
    return TransportMode.car;
  }
}
