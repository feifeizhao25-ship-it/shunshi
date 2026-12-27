import 'dart:io';

Future<String?> readLibraryAssetFile(String path) async {
  final file = File(path);
  if (file.existsSync()) return file.readAsStringSync();
  return null;
}
