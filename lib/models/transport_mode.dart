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
  ),
  train(
    'train',
    'ရထား',
    Icons.train,
    pauseSpeedMps: 1.2,
    pauseAfter: Duration(seconds: 20),
    resumeSpeedMps: 2.0,
  ),
  boat(
    'boat',
    'လှေ',
    Icons.directions_boat,
    pauseSpeedMps: 0.8,
    pauseAfter: Duration(seconds: 20),
    resumeSpeedMps: 1.4,
  ),
  plane(
    'plane',
    'လေယာဉ်',
    Icons.flight,
    pauseSpeedMps: 3.0,
    pauseAfter: Duration(seconds: 30),
    resumeSpeedMps: 5.0,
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

  /// Backend `TravelMode` value. The server has no e-bike mode, so an
  /// e-bike trip syncs as MOTORCYCLE (it stays distinct on-device).
  String get apiValue => switch (this) {
    TransportMode.walk => 'WALK',
    TransportMode.bicycle => 'BIKE',
    TransportMode.motorcycle || TransportMode.eBike => 'MOTORCYCLE',
    TransportMode.car => 'CAR',
    TransportMode.bus => 'BUS',
    TransportMode.train => 'TRAIN',
    TransportMode.boat => 'BOAT',
    TransportMode.plane => 'PLANE',
  };

  static TransportMode fromApiValue(String? raw) => switch (raw?.toUpperCase()) {
    'WALK' || 'HIKE' || 'RUN' => TransportMode.walk,
    'BIKE' => TransportMode.bicycle,
    'MOTORCYCLE' => TransportMode.motorcycle,
    'BUS' => TransportMode.bus,
    'TRAIN' => TransportMode.train,
    'BOAT' => TransportMode.boat,
    'PLANE' => TransportMode.plane,
    _ => TransportMode.car,
  };
}
