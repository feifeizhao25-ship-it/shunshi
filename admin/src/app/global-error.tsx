"use client";

import React from "react";

export default function GlobalError({
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  return (
    <html lang="zh-CN">
      <body className="min-h-screen flex items-center justify-center bg-[#FBF9F5] p-6">
        <div className="max-w-md w-full rounded-2xl border border-[#ECE7DD] bg-white p-8 text-center shadow-sm">
          <h2 className="text-lg font-semibold text-[#2F2821]">页面暂时不可用</h2>
          <p className="mt-2 text-sm text-[#6B5E50]">
            暖时禾页面渲染遇到异常，请刷新重试。
          </p>
          <button
            type="button"
            onClick={() => reset()}
            className="mt-5 inline-flex items-center rounded-full bg-[#3E3428] px-5 py-2 text-sm text-white"
          >
            重新加载
          </button>
        </div>
      </body>
    </html>
  );
}
