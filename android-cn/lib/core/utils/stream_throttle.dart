/// 60ms 流式输出防卡顿节流缓冲器（Frame-Budget Coalescer）。
/// 将逐 token 高频流式片段合并为每 60ms 最多触发一次 UI 刷新，避免掉帧卡顿。
library;

import 'dart:async';

class StreamThrottle {
  StreamThrottle({
    this.interval = const Duration(milliseconds: 60),
    required this.onEmit,
  });

  final Duration interval;
  final void Function(String accumulated) onEmit;

  final StringBuffer _buffer = StringBuffer();
  Timer? _timer;
  bool _dirty = false;

  String get currentText => _buffer.toString();

  void push(String chunk) {
    if (chunk.isEmpty) return;
    _buffer.write(chunk);
    _dirty = true;
    _timer ??= Timer(interval, _flush);
  }

  void _flush() {
    _timer = null;
    if (!_dirty) return;
    _dirty = false;
    onEmit(_buffer.toString());
  }

  void flushNow() {
    _timer?.cancel();
    _timer = null;
    if (_dirty) {
      _dirty = false;
      onEmit(_buffer.toString());
    }
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    _dirty = false;
    _buffer.clear();
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
