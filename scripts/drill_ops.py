#!/usr/bin/env python3
"""告警、备份、回滚、停机开关的演练说明。

只打印步骤，不连接线上，不写数据库，不发告警。
传入 --execute 也会拒绝，避免误跑。
"""
from __future__ import annotations

import argparse
import sys

STEPS = (
    "告警：确认日志里能看到错误级别，不在这里发送通知。",
    "备份：确认备份目录和保留天数已在配置里，不在这里复制数据。",
    "回滚：确认版本链可以校验，不在这里切换线上版本。",
    "停机开关：确认收费和演示账号默认关闭，不在这里改线上开关。",
)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="运维演练只打印步骤")
    parser.add_argument("--execute", action="store_true", help="拒绝。这个脚本不能在线上执行。")
    args = parser.parse_args(argv)
    if args.execute:
        print("拒绝：演练脚本不能在线上执行。", file=sys.stderr)
        return 2
    print("演练（只读，未执行）：")
    for index, step in enumerate(STEPS, start=1):
        print(f"{index}. {step}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
