import 'package:flutter/material.dart';

import '../../../data/services/health_sync_service.dart';

/// 个人页健康数据卡片：授权、读取并展示当日步数与昨夜睡眠。
///
/// 未授权时只展示授权入口，不调用健康读取接口；授权后展示本机缓存的
/// 最近一次同步结果，可重新同步或断开授权。
class HealthSyncSection extends StatefulWidget {
  const HealthSyncSection({super.key, this.service});

  final HealthSyncService? service;

  @override
  State<HealthSyncSection> createState() => _HealthSyncSectionState();
}

class _HealthSyncSectionState extends State<HealthSyncSection> {
  late final HealthSyncService _service;
  HealthSyncData? _data;
  bool _authorized = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? HealthSyncService();
    _load();
  }

  Future<void> _load() async {
    final authorized = await _service.isAuthorized;
    final cached = await _service.loadCached();
    if (!mounted) return;
    setState(() {
      _authorized = authorized;
      _data = cached;
    });
  }

  Future<void> _authorizeAndSync() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final granted = await _service.requestAuthorization();
    final data = granted ? await _service.fetchToday() : null;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _authorized = granted;
      if (data != null) _data = data;
      if (!granted) {
        _error = '未获得健康数据授权，可在系统设置中开启后重试';
      } else if (data == null) {
        _error = '暂未读到健康数据，请稍后重试';
      }
    });
  }

  Future<void> _sync() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final data = await _service.fetchToday();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (data != null) _data = data;
      if (data == null) _error = '暂未读到健康数据，请稍后重试';
    });
  }

  Future<void> _disconnect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    await _service.disconnect();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _authorized = false;
      _data = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.favorite, color: Color(0xFF2F6B4F)),
              const SizedBox(width: 8),
              const Text(
                '健康数据',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '来自 Apple Health / Health Connect，仅读取步数与睡眠，数据只保存在本机，不上传。',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 12),
          if (!_authorized) ...[
            const Text(
              '未授权，授权后可在本页查看今日步数与昨夜睡眠。',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy ? null : _authorizeAndSync,
                child: const Text('授权并同步健康数据'),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: _HealthMetric(
                    label: '今日步数',
                    value: _data?.stepsText ?? '暂无数据',
                  ),
                ),
                Expanded(
                  child: _HealthMetric(
                    label: '昨夜睡眠',
                    value: _data?.sleepText ?? '暂无数据',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _sync,
                    child: const Text('重新同步'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextButton(
                    onPressed: _busy ? null : _disconnect,
                    child: const Text('断开授权'),
                  ),
                ),
              ],
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: Colors.red),
            ),
          ],
        ],
      ),
    );
  }
}

class _HealthMetric extends StatelessWidget {
  const _HealthMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
