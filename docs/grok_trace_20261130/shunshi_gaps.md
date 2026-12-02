# 顺时 / SEASONS 差距清单（2026-11-30）

本文件只记录对照表里状态为「缺失」或「部分实现」、且当时判定不需要主人定的行。
范围是顺时，以及 SEASONS 在本仓库 `android-global` / `ios-global` 的条目。
`seasons-app` 仓库的行保留原文，但不在本仓库改代码。

「已有PR」是清单原文。其中不少后来已经合并进 `main`，以代码为准，不以这一列的「未合并」为准。

## 顺时

### U-顺-DEV
- 需求：实测/上线用生产构建，界面不显示提交号与开发入口
- 缺口说明：—
- 代码证据：11-24 顺时网页为 Flutter 发行构建（本项基本满足）；其余产品见各自条目
- 已有PR：

### U-顺-ENT1
- 需求：同一用户在用户信息/订阅/会员页/额度检查的档位、额度、到期一致（单一权益源）
- 缺口说明：到期态与各接口一致性测试
- 代码证据：backend/app/entitlements_registry.json 为单一登记表；顺5 实测 expires_at=null 且会员中心显示免费
- 已有PR：shunshi#196（清单原文写未合并）

### U-顺-LANG
- 需求：国内版界面与接口全中文（含错误、校验）
- 缺口说明：后端错误翻译层 + CI
- 代码证据：11-24 实测接口吐 Input should be…/string_too_short 等英文；CI 语言检查在 shunshi#198
- 已有PR：shunshi#198（清单原文写未合并）

### T-顺A5
- 需求：安卓登录页不显示 Apple 登录；发送按钮有无障碍名；Release 禁明文 http
- 缺口说明：Apple 入口应按平台隐藏；无障碍标签
- 代码证据：android-cn/lib/presentation/pages/login/login_page.dart 曾有 Apple 登录；AndroidManifest usesCleartextTraffic
- 已有PR：

### T-顺A4
- 需求：「我的」页积分/收藏/订阅按档位显示，不应全为「—」
- 缺口说明：接入权益/积分接口
- 代码证据：安卓分册：免费与养心用户均显示「—」
- 已有PR：

### T-顺A3
- 需求：已完成资料的用户再次登录不应重填四步资料
- 缺口说明：登录后读取已存资料
- 代码证据：安卓分册：每次登录都要求重填四步（34 天×5 人均复现）
- 已有PR：

### T-顺A1
- 需求：健康安全提示点「我知道了」后应只关闭弹窗、回到对话页
- 缺口说明：用 dialog 自身 context 关闭；加 widget 测试
- 代码证据：android-cn/lib/presentation/pages/chat_page.dart showDialog 内 onPressed 用了页面 context
- 已有PR：

### XG-顺12
- 需求：呼吸引导点「开始」计时走动并播放 ≥10 秒
- 缺口说明：播放器状态
- 代码证据：11-24 实测点开始后停在 00:00
- 已有PR：shunshi#201（清单原文写未合并）

### XG-顺11
- 需求：错误码对照：TTS 缺密钥→503「朗读服务暂不可用」；短信未配置→「短信服务暂未开通」；422 校验中文化；体质接口接受中文名
- 缺口说明：TTS 缺密钥仍走 400 通用文案；英文校验错误外露
- 代码证据：backend/app/errors.py；routers/user.py 已有 503「短信服务尚未配置」
- 已有PR：shunshi#197,#200,#207,#208（清单原文写未合并）

### XG-顺10
- 需求：食谱安全提示不截断；兜底内容标来源或删除
- 缺口说明：截断+写死兜底
- 代码证据：11-24 实测「高血压、上火者适量」截成「高血…」
- 已有PR：shunshi#205（清单原文写未合并）

### XG-顺9
- 需求：发行构建所有图片可加载；构建后扫描 404 图片
- 缺口说明：资源路径/回退字体 404
- 代码证据：11-24 同 SHA 实测多处破图
- 已有PR：shunshi#206（清单原文写未合并）

### XG-顺8
- 需求：「我的」页显示已保存昵称
- 缺口说明：昵称未读到
- 代码证据：account_surface.dart name 为空回落「顺时用户」
- 已有PR：shunshi#204（清单原文写未合并）

### XG-顺5
- 需求：会员中心区分「免费/有效/已过期（到期日）」，过期按钮为「续费」，接口返回真实 expires_at
- 缺口说明：无过期态
- 代码证据：membership、profile 搜「已过期|expired」曾为 0；到期用户 expires_at 为空
- 已有PR：shunshi#194（清单原文写未合并）

### XG-顺2
- 需求：首页「今日」按体质/年龄段/城市气候/档位/最近打卡与心情生成，每卡「为什么推荐给你」，设置里有个性化开关
- 缺口说明：推荐生成未按画像分化；长辈未切大字/长辈建议
- 代码证据：personal_home_binding.dart 有 personalization_enabled；11-24 五人首页卡片标题相同
- 已有PR：shunshi#191（清单原文写未合并）

### REQ-S02
- 需求：AI 对话带「AI 生成/不是真人」标识
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：backend/app/aigc.py AI_LABEL；chat 路由引用 ai_disclosure
- 已有PR：

### REQ-S03
- 需求：24 节气日期准确、两端一致
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：backend/app/utils/solar_term_calendar.py 节气表；两端日期一致性需运行比对
- 已有PR：

### REQ-S05
- 需求：SleepWindDown 睡前放松+音频
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：core_skills.py SleepWindDown；audio_player_page.dart 存在；正式音频授权/播放未实测
- 已有PR：

### REQ-S08
- 需求：BodyConstitutionLite 体质轻测（付费）
- 缺口说明：付费门禁常量在 HEAD 存在；国内 android-cn 仍挂 /constitution-test；体质降级未完成
- 代码证据：backend/app/router/core_skills.py PREMIUM_CORE_SKILLS 含 BodyConstitutionLite
- 已有PR：

### REQ-S09
- 需求：FoodTeaRecommender 食疗茶饮去剂量/去处方语言
- 缺口说明：沿用账本：未引用具体代码路径，本轮未重新追溯
- 代码证据：core_skills.py FoodTeaRecommender 在列；茶饮文案未逐条复核
- 已有PR：

### REQ-S13
- 需求：FamilyCareDigest 家庭关怀摘要/关怀消息
- 缺口说明：family.py 改为读注册表，未加定时推送
- 代码证据：core_skills.py FamilyCareDigest 存在；未检出 digest 定时任务
- 已有PR：

### REQ-S14
- 需求：生命周期四阶段判定/历史/手动更新
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：router/lifecycle.py /stage /profile /recommendations；内部记录历史表但无历史查询路由
- 已有PR：

### REQ-S15
- 需求：记忆：列表/详情/改/删/清空/导出/搜索/保留天数
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：router/memory.py /list、DELETE /all、retention_days；单条更新/搜索路由未见
- 已有PR：

### REQ-S18
- 需求：支付/恢复购买（微信/支付宝/Apple/Google）
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：router/subscription.py create-order、verify-payment；真实支付/退款未实测
- 已有PR：

### REQ-S20
- 需求：Skills/RAG 来源与审核
- 缺口说明：逐 Skill 审核门禁仍未全覆盖
- 代码证据：backend/app/rag/*
- 已有PR：

### REQ-S23
- 需求：通知/提醒/推送
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：services/push_scheduler.py PushScheduler；真机推送未验
- 已有PR：

### REQ-S24
- 需求：隐私/注销/数据导出
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：services/account_erasure.py；真机/生产未验
- 已有PR：

### REQ-S25
- 需求：报告导出 PDF/Word
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：router/memory.py export_report pdf|docx|md；services/report_export.py
- 已有PR：

### REQ-S26
- 需求：深色模式/长辈大字适配
- 缺口说明：大字/朗读效果仍需真机
- 代码证据：settings_page_v2.dart elder_mode
- 已有PR：

### REQ-S27
- 需求：国内版全中文
- 缺口说明：门禁已接入 CI；账单曾阻塞，本地代理跑通过
- 代码证据：.github/workflows/ci.yml verify_zh_ui_dart.py
- 已有PR：

### REQ-S29
- 需求：国际版 SEASONS 独立产品/英文
- 缺口说明：品牌名冲突解除；主题类名 ShunShiTheme 等内部标识仍在；隐私条款主体等未完
- 代码证据：android-global/lib/main.dart title SEASONS
- 已有PR：

### REQ-S31
- 需求：图片/视频/语音多模态 + AI 标识
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：router/multimodal_videos.py、multimodal_speech.py；视频生成真实可用性未测
- 已有PR：

### REQ-S32
- 需求：Watch/音箱/车机/企业版等战略预留
- 缺口说明：沿用账本：引用文件自上次复核基线到当前 main 未变动
- 代码证据：backend/app/router/wearable.py 仅后端占位；无可穿戴/车机客户端
- 已有PR：

### REQ-D3-01 至 REQ-D3-19、REQ-D3-19-S、REQ-D3-P
- 说明：总纲级准确性、文化适配、中英隔离、权益账本、时效、公式渲染、场景矩阵、国内合规、个性化、无障碍、真实 UI 验收、PDF 排版、5 类用户 7 天主卡、P0–P3 优先级。多数为跨产品证据或未重新追溯，没有单一可改的代码点。
- 已有PR：

### REQ-R5X-5
- 需求：新能源席位 1/1/3/10/10
- 缺口说明：展示与注册表不一致（energy 仓库）
- 代码证据：energy entitlements.json，不在本仓库
- 已有PR：

### REQ-R5X-6
- 需求：见己额度 20/60
- 缺口说明：沿用账本
- 代码证据：jianji entitlements，不在本仓库
- 已有PR：

### REQ-D4S-01
- 需求：节气日期计算统一，不得写死
- 缺口说明：沿用账本：未引用具体代码路径
- 代码证据：见 B2-D4-SS-1-1，android-cn 固定月日兜底仍在
- 已有PR：

### REQ-D4S-17
- 需求：O-3 主体级红线回放集 0 泄漏
- 缺口说明：re-traced at head，未改
- 已有PR：

### REQ-D4S-18
- 需求：O-4 每晚截图门禁五身份×两版本
- 缺口说明：四仓均未见每晚截图门禁
- 已有PR：

### REQ-D4S-19
- 需求：O-5 代码卫生
- 缺口说明：jianji 部分已清；energy 旧目录未核
- 已有PR：

### REQ-D4S-20
- 需求：O-6 可观测性与成本护栏
- 缺口说明：沿用账本
- 代码证据：contentflow / jianji，不在本仓库
- 已有PR：

### B2-P1007-5
- 需求：不得删除或隐藏任何「AI生成」标识；不提交 db/密钥
- 缺口说明：是否有删除/隐藏需逐提交审计
- 已有PR：

### B2-R1013-1
- 需求：公开内容不得推荐中成药/方剂
- 缺口说明：成药名门禁仍只在安全规则，未见专门成药名 CI 扫描
- 代码证据：scripts/verify_banned_claims.py；safety/rules.py
- 已有PR：

### B2-R1013-2
- 需求：危机热线仅 12356（+120/110）
- 缺口说明：未变化；CN 端回放未跑
- 代码证据：safety/config.py 12356；988/911 仅国际表
- 已有PR：

### B2-R1013-3
- 需求：节气天文算法 2024–2035；节假日仅录 2026 年
- 缺口说明：与香港天文台对照仍未运行
- 代码证据：ultimate_home_page.dart 兜底字面量仍在（行号以旧基线为准）
- 已有PR：

### B2-M3-6
- 需求：免费/内容订阅/会员权益清单（含七天计划 unionid 一生一次）
- 缺口说明：unionid 一生一次未检
- 已有PR：

### B2-M3-8
- 需求：拟人化规则：AI 身份、2 小时提醒、结束陪伴
- 缺口说明：presence_level.py 有 2 小时判断；结束陪伴入口未核
- 已有PR：

### B2-M6-2
- 需求：flutter analyze 零错误；真机走注册/出生年份/AI 标识/支付页并录屏
- 缺口说明：analyzer 门禁加严；真机录屏仍未做
- 已有PR：

### B2-M6-4
- 需求：显式标识每条 AI 输出；隐式标识写文件元数据
- 缺口说明：隐式元数据标识（GB45438）未找到
- 代码证据：backend/app/aigc.py
- 已有PR：

### B2-M6-5
- 需求：回归：中成药/主治已删、12356、录入 2027 节假日、修首页目标卡每天重复
- 缺口说明：2027 节假日待国务院发文
- 代码证据：backend/app/data/cn_holidays.json 无 2027
- 已有PR：

### B2-M6-6
- 需求：告警、每日备份、回滚与停机开关演练
- 缺口说明：备份脚本在；演练无记录（非代码）
- 已有PR：

### B2-M6-7
- 需求：五个采集点写 ss_pool/ss_plan；加企微 5 分钟内自动交付
- 缺口说明：未检出采集点与 5 分钟自动交付
- 已有PR：

### B2-S05-03
- 需求：去「主治」；药食同源目录；哺乳期永远拿不到麦冬地黄
- 缺口说明：过滤上线，但明确不加入麦冬/地黄，与需求相反
- 代码证据：backend/app/safety/contraindications.py
- 已有PR：

### B2-S05-04
- 需求：CI 禁止新增英文报错；错误码中文表；模型输出语言检测
- 缺口说明：中文错误码表/模型输出语言检测重试未找到
- 已有PR：

### B2-S05-05
- 需求：国际版文件/stripe 依赖移出国内构建；国内镜像 grep seasons|stripe 为 0
- 缺口说明：键名 seasons_* 仍在
- 已有PR：

### B2-S05-07
- 需求：节气按北京时间；内容显示复核日期，过期自动降级；每周过期巡检提前 30 天提醒
- 缺口说明：过期自动降级/30 天提醒未核
- 已有PR：

### B2-S05-08
- 需求：对话 Markdown；穴位/八段锦图；每屏 1 个实心主按钮；深色+200% 字号；尊重减少动态
- 缺口说明：未检出 disableAnimations
- 已有PR：

### B2-S05-11
- 需求：月度养生小结 PDF + Word + CSV
- 缺口说明：沿用账本
- 代码证据：backend/app/services/report_export.py
- 已有PR：

### B2-S05-14
- 需求：医疗边界禁词入 CI；每卡「报告错误」24h 处理
- 缺口说明：医疗禁词未作为完整 CI 项核完
- 已有PR：

### B2-D4-SS-1-1
- 需求：节气唯一后端；删除节气名字面量默认值
- 缺口说明：未变化
- 代码证据：android-cn ultimate_home_page.dart 节气字面量兜底（行号以旧基线为准）
- 已有PR：

### B2-D4-SS-1-4
- 需求：tests/oracle 节气/膳食/WHO/CDC
- 缺口说明：每周看板未见
- 已有PR：

### B2-D4-SS-2-1
- 需求：每节气 4 张文化卡全部带出处
- 缺口说明：逸周书出处未落到 sources
- 已有PR：

### B2-D4-SS-3-2
- 需求：卡片三层；术语白话；大字+语音朗读
- 缺口说明：三层卡片文案未逐项核
- 已有PR：

### B2-D4-SS-4-2
- 需求：国内无 ShunShi AI；默认昵称「顺时用户」+4 位，不用「顺时小朋友」
- 缺口说明：代码可改
- 代码证据：旧基线 profile_page_v2.dart 仍写「顺时小朋友」
- 已有PR：

### B2-D4-SS-5-1
- 需求：首页栏目顺序；下线 Pressure Points/Body Types
- 缺口说明：下线完成；其余栏目顺序未核到
- 代码证据：android-global/ios-global library_page.dart
- 已有PR：

### B2-D4-SS-7-2
- 需求：天气接入并显示来源；切城市卡片变化
- 缺口说明：国内仍用 Open-Meteo 而非气象局
- 代码证据：backend/app/router/weather_wellness.py
- 已有PR：

### B2-D4-SS-9-1
- 需求：flutter_markdown_plus；国内引入 video_player
- 缺口说明：pubspec 无 video_player
- 已有PR：

### B2-D4-SS-10-1
- 需求：首页一主三辅 ≤4 卡；统一空/加载/错误态
- 缺口说明：home_cards 3–5 卡
- 已有PR：

### B2-D4-SS-11-1
- 需求：12 场景×3 问法矩阵每晚全绿
- 缺口说明：ci.yml 无 schedule
- 已有PR：

### B2-D4-SS-13-1
- 需求：6 维度画像；卡片「因为你选了××」；可关闭个性化
- 缺口说明：未变化
- 代码证据：personal_home_service.py personalization_enabled
- 已有PR：

### B2-D4-SS-16-1
- 需求：每晚截图门禁国内/国际各 24 路由
- 缺口说明：有 axe smoke，夜间截图门禁未建
- 已有PR：

### B2-D4-SS-17-1
- 需求：后端生成节气手账 PDF/Word
- 缺口说明：Noto CJK 嵌入/手账结构未见
- 已有PR：

### B2-D4-SS-18-1
- 需求：技能元数据无来源不上线；穴位国内仅文化、国际下线
- 缺口说明：技能元数据门禁未全覆盖
- 已有PR：

### B10-016 至 B15-002
- 说明：历史补丁、设计文档、审计快照、开发提示词。多数写明「不当现行未合并授权」或「历史线索非未修证明」，不作为本轮改代码依据。
- 行 ID：B10-016、B10-021、B11-013、B11-017、B11-018、B11-019、B11-020、B11-022、B12-001、B13-002、B13-005、B13-010、B13-011、B14-008、B15-001、B15-002

## SEASONS（本仓库 android-global / ios-global；seasons-app 只记录）

### U-季-LANG
- 需求：国际版界面与接口全英文
- 缺口说明：后端字段语言检查
- 已有PR：seasons-app#44（另一仓库，本轮不改）

### U-季-INDEP
- 需求：国际版独立设计，不是国内翻译
- 缺口说明：信息架构与内容未独立
- 已有PR：

### XG-季15、XG-季13、XG-季12、XG-季10、XG-季9、XG-季8、XG-季7、XG-季4、XG-季3、XG-季2
- 说明：证据和已有 PR 都在 seasons-app。本仓库不改那个仓库。
- 已有PR：seasons-app#52、#50、#42、#49、#47、#46、#45、#39、#37、#41、#36、#35

### REQ-S29（SEASONS）
- 需求：国际版独立产品/英文
- 缺口说明：内部类名仍在；隐私条款主体未完
- 代码证据：android-global/lib/main.dart title SEASONS
- 已有PR：

### REQ-D4S-01 / B2-D4-SS-1-1（SEASONS）
- 需求：节气日期不得写死
- 代码证据：android-cn 固定月日兜底（旧行号）
- 已有PR：

### REQ-D4S-05
- 需求：国际版非翻译：人民币价/原始 i18n 键/南半球季节
- 缺口说明：南半球默认值仍未修（证据在 seasons-app）
- 已有PR：

### B2-D4-SS-5-1（SEASONS）
- 需求：首页栏目；下线 Pressure Points/Body Types
- 代码证据：android-global/ios-global library_page.dart
- 已有PR：

### B2-D4-SS-7-2（SEASONS）
- 需求：天气来源
- 代码证据：backend/app/router/weather_wellness.py Open-Meteo
- 已有PR：

### B2-D4-SS-11-1 / B2-D4-SS-16-1（SEASONS）
- 需求：每晚场景矩阵与截图门禁
- 缺口说明：ci.yml 无 schedule
- 已有PR：

### B13-005、B14-003、B14-010、B15-003（SEASONS）
- 说明：摘要索引、历史 README、产物链接。不作为本轮改代码依据。
