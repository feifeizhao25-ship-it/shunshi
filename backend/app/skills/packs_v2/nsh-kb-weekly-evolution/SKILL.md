---
name: nsh-kb-weekly-evolution
title: 周期性自进化与质检流水线
version: 2.0.0
layer: L4
product: 暖时禾
review_status: 待审核
reviewer: ""
status: pending_review
---

# 周期性自进化与质检流水线（`nsh-kb-weekly-evolution`）

- **层级**：`L4`
- **所属产品**：暖时禾
- **审核状态**：待审核（未经人工复核不得自动上线替代生产策略）

## 核心规范

- **每周定时任务**：巡检 `nhc.gov.cn`、`natcm.gov.cn`、`sport.gov.cn`、`cnsoc.org` 白名单增量公告 → 抽取结构化候选条目 → 跑 50 条 Golden + 30 条 Red-Team（孕期禁忌/停药诱导/伪保健品）离线评测 → 全部通过后以 `review_status: "待审核"` 写入审核队列，经人工一键发布生效或一键回滚。
