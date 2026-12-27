import 'dart:io';

import 'package:path_provider/path_provider.dart';

class TripMediaStore {
  static Future<Directory> root() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}${Platform.pathSeparator}trip_media');
  }

  static Future<String> import(
    File source, {
    required String tripId,
    required String extension,
  }) async {
    final dir = Directory(
      '${(await root()).path}${Platform.pathSeparator}$tripId',
    );
    await dir.create(recursive: true);
    final name = '${DateTime.now().microsecondsSinceEpoch}.$extension';
    final dest = File('${dir.path}${Platform.pathSeparator}$name');
    await source.copy(dest.path);
    return '$tripId${Platform.pathSeparator}$name';
  }

  static Future<File> resolve(String relativePath) async {
    return File('${(await root()).path}${Platform.pathSeparator}$relativePath');
  }

  static Future<void> delete(String relativePath) async {
    final file = await resolve(relativePath);
    if (await file.exists()) await file.delete();
  }

  static Future<void> deleteTrip(String tripId) async {
    final dir = Directory(
      '${(await root()).path}${Platform.pathSeparator}$tripId',
    );
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
