"""国内客户端用 /api/v1/shunshi，转到现有的 /api/v1/seasons 处理函数。

不改 Bundle ID，也不改国际版仍在使用的 /api/v1/seasons 路径。
"""
from __future__ import annotations

PREFIX = "/api/v1/shunshi"
TARGET = "/api/v1/seasons"


def rewrite_domestic_path(path: str) -> str:
    if path == PREFIX or path.startswith(PREFIX + "/"):
        return TARGET + path[len(PREFIX):]
    return path


class DomesticPathAliasMiddleware:
    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope.get("type") == "http":
            path = scope.get("path") or ""
            rewritten = rewrite_domestic_path(path)
            if rewritten != path:
                scope = dict(scope)
                scope["path"] = rewritten
                scope["raw_path"] = rewritten.encode("utf-8")
        await self.app(scope, receive, send)
