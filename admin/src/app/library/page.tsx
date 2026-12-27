'use client';

import { useEffect, useState } from 'react';
import Sidebar from '../sidebar';
import { fetchAPI, postAPI } from '@/lib/api';

interface Entry {
  id: string;
  title: string;
  category: string;
  review_status: string;
  summary?: string;
}

export default function LibraryReviewPage() {
  const [entries, setEntries] = useState<Entry[]>([]);
  const [preview, setPreview] = useState(false);
  const [pending, setPending] = useState(0);
  const [approved, setApproved] = useState(0);
  const [reviewer, setReviewer] = useState('');
  const [error, setError] = useState('');
  const [message, setMessage] = useState('');
  const [loading, setLoading] = useState(true);

  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    const controller = new AbortController();
    async function load() {
      setLoading(true);
      setError('');
      try {
        const result = await fetchAPI<{ success?: boolean; entries?: Entry[]; preview_pending?: boolean; pending_count?: number; approved_count?: number; error?: unknown }>(
          '/api/v1/admin/library/entries',
          { signal: controller.signal },
        );
        if (controller.signal.aborted) return;
        if (result.error || result.success !== true || !Array.isArray(result.entries)) throw new Error();
        setEntries(result.entries);
        setPreview(result.preview_pending === true);
        setPending(result.pending_count ?? 0);
        setApproved(result.approved_count ?? 0);
      } catch {
        if (!controller.signal.aborted) setError('读取资料库失败，请检查管理员登录状态后重试');
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }
    void load();
    return () => controller.abort();
  }, [attempt]);

  async function togglePreview() {
    setMessage('');
    const result = await postAPI<{ success?: boolean; preview_pending?: boolean; error?: unknown }>(
      '/api/v1/admin/library/preview',
      { enabled: !preview },
    );
    if (result.success === true) {
      setPreview(result.preview_pending === true);
      setMessage(result.preview_pending ? '已打开待审核预览，普通用户端仍默认隐藏。' : '已关闭待审核预览。');
    } else {
      setError('预览开关没有保存成功');
    }
  }

  async function approve(id: string) {
    setMessage('');
    setError('');
    if (!reviewer.trim()) {
      setError('请先填写审核人姓名，系统不会代签。');
      return;
    }
    const result = await postAPI<{ success?: boolean; error?: unknown }>(
      `/api/v1/admin/library/approve/${encodeURIComponent(id)}`,
      { reviewer: reviewer.trim() },
    );
    if (result.success === true) {
      setMessage(`已放行 ${id}`);
      setAttempt((n) => n + 1);
    } else {
      setError(typeof result.error === 'string' ? result.error : '审核没有完成');
    }
  }

  return (
    <div className="flex min-h-screen bg-gray-50">
      <Sidebar active="/library" />
      <main className="flex-1 p-6">
        <h1 className="text-2xl font-bold text-gray-800">资料库审核</h1>
        <p className="mt-2 text-sm text-gray-600">新增官方条目默认「待审核」，普通用户看不到。必须由审核人本人填写姓名后才能放行。</p>
        <div className="mt-4 flex flex-wrap items-center gap-3">
          <span className="rounded bg-orange-50 px-3 py-1 text-sm text-orange-700">待审核 {pending}</span>
          <span className="rounded bg-green-50 px-3 py-1 text-sm text-green-700">已审核 {approved}</span>
          <button onClick={() => void togglePreview()} className="rounded bg-blue-600 px-3 py-1.5 text-sm text-white">
            {preview ? '关闭测试预览' : '打开测试预览'}
          </button>
        </div>
        <label className="mt-4 block text-sm text-gray-700">
          审核人姓名
          <input
            value={reviewer}
            onChange={(e) => setReviewer(e.target.value)}
            className="mt-1 w-full max-w-sm rounded border border-gray-300 px-3 py-2"
            placeholder="请填写真实审核人姓名"
          />
        </label>
        {error && <p className="mt-3 text-sm text-red-600">{error}</p>}
        {message && <p className="mt-3 text-sm text-green-700">{message}</p>}
        {loading ? (
          <p className="mt-6 text-sm text-gray-500">正在加载…</p>
        ) : (
          <ul className="mt-6 space-y-3">
            {entries.map((entry) => (
              <li key={entry.id} className="rounded-lg border border-gray-200 bg-white p-4">
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <p className="font-semibold text-gray-800">{entry.title}</p>
                    <p className="mt-1 text-xs text-gray-500">{entry.id} · {entry.category} · {entry.review_status}</p>
                    {entry.summary && <p className="mt-2 text-sm text-gray-600">{entry.summary}</p>}
                  </div>
                  {entry.review_status === '待审核' && (
                    <button onClick={() => void approve(entry.id)} className="shrink-0 rounded bg-emerald-600 px-3 py-1.5 text-sm text-white">
                      审核放行
                    </button>
                  )}
                </div>
              </li>
            ))}
          </ul>
        )}
      </main>
    </div>
  );
}
