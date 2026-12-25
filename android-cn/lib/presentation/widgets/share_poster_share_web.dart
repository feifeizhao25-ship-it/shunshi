import 'dart:typed_data';

import 'share_poster_download.dart';

Future<void> sharePosterImage({
  required Uint8List bytes,
  required String text,
  required String title,
}) {
  return downloadPosterBytes(bytes, 'shunshi-poster.png');
}
