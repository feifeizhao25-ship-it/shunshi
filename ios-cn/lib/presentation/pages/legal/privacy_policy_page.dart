import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../design_system/theme.dart';
import '../../../core/router/safe_pop.dart';
import '../../../design_system/app_colors.dart';
import '../../../design_system/t1_tokens.dart';
import '../../../design_system/t1_widgets.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? ShunShiColors.darkBackground : AppColors.background(context);
    final textColor = isDark ? AppColors.textPrimary(context) : AppColors.textSecondary(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => safePop(context),
        ),
        title: const Text('隐私政策',
            style: TextStyle(fontFamily: ShunShiTypography.serifFamily)),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        children: [
          _sectionTitle(context, '暖时禾隐私政策'),
          _body(
                    '最后更新日期：2026年12月28日\n'
            '运营者：北京艾瑞见时科技有限公司。个人信息存放在中国境内。',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '一、信息收集范围'),
          _body(
            '我们收集以下信息，用来提供节气与作息安排。体质、作息等与健康有关的内容属于敏感个人信息，只在你填写后用于这些生活提示，不构成医疗诊断，也不用于训练模型。当前没有单独的训练同意开关，因为不会拿这些内容去训练模型。\n\n'
            '1.1 账户信息\n'
            '• 注册信息：手机号码、微信账号标识、昵称、头像\n'
            '• 认证信息：登录凭证、设备标识符\n\n'
            '1.2 健康与养生数据\n'
            '• 节气生活习惯自测结果（中医几种生活习惯分类）\n'
            '• 养生偏好（节气调养、饮食、运动）\n'
            '• 每日打卡数据（睡眠、运动、饮食记录）\n'
            '• 健康应用数据同步（经你授权后读取）：当日步数与昨夜睡眠时长，仅保存在本机，不上传服务器；可在个人页断开授权并清除本机缓存\n'
            '• AI 对话记录（养生咨询内容）\n\n'
            '1.3 设备与技术信息\n'
            '• 设备型号、操作系统版本\n'
            '• 应用版本、语言设置\n'
            '• 网络状态（无线网络或移动数据）\n'
            '• 崩溃日志与性能数据\n\n'
            '1.4 位置信息\n'
            '• 粗略位置（城市级别），用于提供节气与时令建议\n'
            '• 我们不会收集精确的卫星定位信息',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '二、信息使用目的'),
          _body(
            '您的信息仅用于以下目的：\n\n'
            '2.1 核心服务\n'
            '• 提供个性化养生建议和节气调养方案\n'
            '• 首页提示会使用您自己填写的省份（只到省级）和年龄段、您设置的目标，以及最近 7 天完成的小行动，用来给出节气、气候和作息方面的生活提示；不填写就不使用，省份可以随时修改或清除；年龄段同时用于未成年人和老年用户的保护规则\n'
            '• 生成 AI 对话回答和体质分析报告\n'
            '• 家庭成员健康状态共享（需您明确授权）\n\n'
            '2.2 服务改进\n'
            '• 分析使用数据以改善产品体验\n'
            '• 优化 AI 模型的养生推荐质量\n'
            '• 进行去标识化统计分析\n\n'
            '2.3 安全保障\n'
            '• 检测和防范欺诈、滥用行为\n'
            '• 身份验证和账户安全保护',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '三、第三方信息共享'),
          _body(
            '我们不会出售您的个人数据。在以下场景中，我们可能与第三方共享必要信息：\n\n'
            '3.1 服务提供商\n'
            '• 支付服务：用于处理订阅和购买（支付宝、微信支付）\n'
            '• 推送服务：用于发送通知（极光推送及系统推送通道）\n'
            '• 云存储：用于数据备份与同步（阿里云/腾讯云）\n'
            '• AI 服务：用于生成养生建议（深度求索 DeepSeek、硅基流动 SiliconFlow，均为境内服务商）\n'
            '• 短信服务：用于发送登录验证码（境内短信服务商）\n\n'
            '3.2 法律要求\n'
            '• 遵守法律法规、法院命令或政府要求\n'
            '• 保护我们和他人的权利、财产或安全\n\n'
            '3.3 共享限制\n'
            '所有第三方合作伙伴均需签署数据处理协议，确保其数据处理符合本隐私政策和适用法律。',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '四、数据安全措施'),
          _body(
            '4.1 传输安全\n'
            '• 所有网络通信使用 1.2 及以上版本的传输层加密\n'
            '• 接口请求采用 HTTPS 加密协议\n\n'
            '4.2 存储安全\n'
            '• 用户密码只保存加盐哈希，不保存明文\n'
            '• 数据库访问采用最小权限原则\n\n'
            '4.3 运营安全\n'
            '• 定期进行安全审计与渗透测试\n'
            '• 员工访问敏感数据需多因素认证\n'
            '• 数据泄露应急预案已建立并定期演练',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '五、您的权利'),
          _body(
            '5.1 根据《个人信息保护法》，您享有以下权利：\n\n'
            '• 知情权：了解我们收集、使用您个人信息的目的和方式\n'
            '• 访问权：查看我们持有的您的个人数据\n'
            '• 更正权：更正不准确的个人数据\n'
            '• 删除权：要求删除您的个人数据\n'
            '• 导出权：以通用格式导出您的数据\n'
            '• 撤回同意权：随时撤回对数据处理的同意\n'
            '• 自动化决策拒绝权：拒绝仅通过自动化决策做出的分析\n\n'
            '5.2 行使权利\n'
            '你可以通过应用内「设置」里的导出和注销行使这些权利，也可以打开「意见反馈」联系我们。我们将在 15 个工作日内回复。',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '六、数据保留'),
          _body(
            '• 账户存续期间：保留所有必要数据以提供服务\n'
            '• 账户注销时：立即删除您的个人数据（对话、记录、家庭成员等）\n'
            '• 法律要求：部分数据可能依法保留更长时间（如交易记录保留 5 年）\n'
            '• 匿名化数据：去标识化后的统计数据可无限期保留',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '七、未成年人保护'),
          _body(
            '我们不向 16 周岁以下未成年人提供服务。如果我们在不知情的情况下收集了未成年人的数据，将在发现后立即删除。',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '八、隐私政策更新'),
          _body(
            '我们可能会不定期更新本隐私政策。重大变更将通过应用内通知或邮件方式告知您。继续使用本应用即表示您同意更新后的政策。',
            textColor,
          ),
          const SizedBox(height: 12),
          _sectionTitle(context, '九、联系我们'),
          _body(
            '数据保护相关问题：\n'
            '• 运营者：北京艾瑞见时科技有限公司\n'
            '• 联系方式：请打开应用内「意见反馈」\n\n'
            '我们将在 15 个工作日内回复您的请求。',
            textColor,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('privacy-feedback-entry'),
              onPressed: () => context.push('/feedback'),
              child: const Text('打开意见反馈'),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 8),
      child: T1Card(
        inset: true,
        child: Row(
          children: [
            const T1IconTile(icon: Icons.article_rounded),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                  color: AppColors.textPrimary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: T1Tokens.bodyMaxWidth),
        child: Text(
          text,
          style: TextStyle(fontSize: 15, color: color, height: 25 / 15, letterSpacing: 0),
        ),
      ),
    );
  }
}
