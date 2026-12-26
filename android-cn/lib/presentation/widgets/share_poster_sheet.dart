import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../data/models/share_poster_payload.dart';
import '../../design_system/theme.dart';
import 'share_poster_download.dart';
import 'share_poster_share.dart';

/// 中文图文海报：默认脱敏，带顺时与合规标识。
class SharePosterCard extends StatelessWidget {
  const SharePosterCard({super.key, required this.payload});

  final SharePosterPayload payload;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('share-poster-card'),
      width: 320,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF7F1E6), Color(0xFFE7F0E4)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x332D5A3D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF2D5A3D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('顺', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Text(payload.brand, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF2D5A3D), fontFamily: ShunShiTypography.serifFamily)),
              const Spacer(),
              Text(payload.term, style: const TextStyle(fontSize: 14, color: Color(0xFF4A7C59), fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 20),
          Text(payload.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFF1F2A24), fontFamily: ShunShiTypography.serifFamily, height: 1.3)),
          if (payload.subtitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(payload.subtitle, style: const TextStyle(fontSize: 14, color: Color(0xFF4A5A50))),
          ],
          const SizedBox(height: 12),
          Text(payload.summary, style: const TextStyle(fontSize: 15, height: 1.6, color: Color(0xFF314038))),
          const SizedBox(height: 12),
          ...payload.lines.map((line) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('· $line', style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF314038))),
              )),
          const SizedBox(height: 16),
          Text(payload.privacyNote, style: const TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5C6B62))),
          const SizedBox(height: 6),
          Text(payload.disclaimer, style: const TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF5C6B62))),
          if (payload.aiLabel.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(payload.aiLabel, key: const Key('share-poster-ai-label'), style: const TextStyle(fontSize: 12, color: Color(0xFF5C6B62))),
          ],
        ],
      ),
    );
  }
}

class SharePosterSheet {
  static Future<void> show(BuildContext context, SharePosterPayload payload) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SharePosterSheetBody(payload: payload),
    );
  }
}

class _SharePosterSheetBody extends StatefulWidget {
  const _SharePosterSheetBody({required this.payload});
  final SharePosterPayload payload;

  @override
  State<_SharePosterSheetBody> createState() => _SharePosterSheetBodyState();
}

class _SharePosterSheetBodyState extends State<_SharePosterSheetBody> {
  final _boundaryKey = GlobalKey();
  bool _busy = false;

  Future<Uint8List?> _capture() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  }

  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final bytes = await _capture();
      if (bytes == null) throw StateError('海报还没有画好');
      await sharePosterImage(bytes: bytes, text: widget.payload.shareText, title: widget.payload.title);
      if (mounted && kIsWeb) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('海报图片已开始下载')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('海报暂时分享不了，可以先复制文字')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyText() async {
    await Clipboard.setData(ClipboardData(text: widget.payload.shareText));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('分享文字已复制，可以发给家人')));
    }
  }

  Future<void> _downloadWeb() async {
    setState(() => _busy = true);
    try {
      final bytes = await _capture();
      if (bytes == null) throw StateError('海报还没有画好');
      await downloadPosterBytes(bytes, 'shunshi-poster.png');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('海报图片已开始下载')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('海报暂时下载不了，可以先复制文字')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('分享海报', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              RepaintBoundary(
                key: _boundaryKey,
                child: SharePosterCard(payload: widget.payload),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('share-poster-system'),
                  onPressed: _busy ? null : _shareImage,
                  child: Text(kIsWeb ? '下载海报图片' : '系统分享海报'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('share-poster-copy'),
                  onPressed: _copyText,
                  child: const Text('复制文字'),
                ),
              ),
              if (kIsWeb) ...[
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('share-poster-download'),
                  onPressed: _busy ? null : _downloadWeb,
                  child: const Text('再次下载图片'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
