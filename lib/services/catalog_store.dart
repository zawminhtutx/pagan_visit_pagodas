import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'package:bagan_pilgrimage/models/city_catalog.dart';

class CatalogStore {
  CatalogStore._();

  static const _fileName = 'city_catalogs.json';

  static Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<List<CityCatalog>> load() async {
    final file = await _file();
    if (!await file.exists()) return const [];
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map)
            CityCatalog.fromJson(Map<String, dynamic>.from(item)),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> save(List<CityCatalog> catalogs) async {
    final file = await _file();
    await file.writeAsString(
      jsonEncode([for (final catalog in catalogs) catalog.toJson()]),
    );
  }
}
