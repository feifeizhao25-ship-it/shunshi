import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> sharePosterImage({
  required Uint8List bytes,
  required String text,
  required String title,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/shunshi-poster.png');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path, mimeType: 'image/png')],
    text: text,
    title: title,
  ));
}
