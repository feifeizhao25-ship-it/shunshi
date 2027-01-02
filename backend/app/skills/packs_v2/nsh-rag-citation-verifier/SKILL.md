---
name: nsh-rag-citation-verifier
title: Hybrid RAG 句级溯源核验
version: 2.0.0
layer: L1
product: 暖时禾
review_status: 待审核
reviewer: ""
status: pending_review
---

# Hybrid RAG 句级溯源核验（`nsh-rag-citation-verifier`）

- **层级**：`L1`
- **所属产品**：暖时禾
- **审核状态**：待审核（未经人工复核不得自动上线替代生产策略）

## 核心规范

- **检索集合**：`solar_terms`（节气）、`tcm_constitution`（九种体质）、`food_herb_homology`（药食同源）、`qigong_acupoint`（功法穴位）、`sleep_family`（睡眠与家庭养护）。
- **溯源规则**：每条引用官方目录、标准定位（如 GB/T 12346-2021）或膳食/睡眠数字的结论，必须绑定可核验 `source.title + doc_no + url`，严禁模型自由发挥编造文号。
