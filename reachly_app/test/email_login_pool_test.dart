import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/services/email_auth.dart';

/// 这一组测试守的是「共享 Firebase Auth 用户池」带来的一类回归。
///
/// 背景（实测复现过）：本项目复用 emouse-b2ee7，它同时承载 FuelTrack /
/// BuckLog / ThingLog / Bibliomancy / Reachly 等多个 App，**它们共用一个
/// Auth 用户池**。用户随手输入的 gmail / qq / 163 邮箱很可能早已被另一个
/// App 占用，注册时报 `EMAIL_EXISTS`，用户只看到「邮箱已存在」而无从下手。
///
/// 这里测的是**那个补偿逻辑与域名提示**，不是 Firebase 本身
/// （Firebase 的行为已用 `_tools/repro_email_exists.py` 在真实后端验证过）。
void main() {
  group('测试邮箱域名约定', () {
    test('建议域名是保留域名 example.com', () {
      expect(kTestEmailDomain, 'example.com');
    });

    test('默认关闭；只有内部测试包通过构建参数开启', () {
      // 生产包（App Store）不得出现这个入口：弹层文案带
      // "For two-device testing only"，是明确的提审风险。
      // 现在的判定是构建期开关 `bool.fromEnvironment('ENABLE_EMAIL_LOGIN')`：
      // 不带 define 时必为 false —— 这条断言即为「默认值不能变」的守卫。
      // 内部测试包由 `_tools/build_apk.py` 注入 true；生产包用 --production。
      expect(kEnableEmailLogin, isFalse,
          reason: '默认必须是关闭（测试里没有注入 define）');
    });
  });

  group('域名判定：公共域名 vs 本 App 专用域名', () {
    // 复刻弹层里 _looksLikePublicDomain 的判定规则。
    // 之所以复刻而不是直接调私有 getter：它依赖 widget 状态，
    // 而这条规则本身是纯函数，值得独立钉住。
    bool looksPublic(String raw) {
      final String email = raw.trim().toLowerCase();
      final int at = email.indexOf('@');
      if (at < 0 || at == email.length - 1) return false;
      final String domain = email.substring(at + 1);
      if (domain.isEmpty) return false;
      return domain != kTestEmailDomain &&
          !domain.endsWith('.$kTestEmailDomain');
    }

    test('example.com 与子域都算专用', () {
      expect(looksPublic('alice@example.com'), isFalse);
      expect(looksPublic('alice@a.example.com'), isFalse);
    });

    test('大小写与空格不影响判定', () {
      expect(looksPublic('  Alice@Example.COM  '), isFalse);
    });

    test('公共域名会被识别出来（这些正是撞车高发区）', () {
      expect(looksPublic('abc@gmail.com'), isTrue);
      expect(looksPublic('123456@qq.com'), isTrue);
      expect(looksPublic('ttt@163.com'), isTrue);
      expect(looksPublic('me@outlook.com'), isTrue);
    });

    test('未输完 / 无 @ 时不误报提示', () {
      expect(looksPublic(''), isFalse);
      expect(looksPublic('alice'), isFalse);
      expect(looksPublic('alice@'), isFalse);
      expect(looksPublic('@example.com'), isFalse);
    });

    test('形似但不是子域的域名不算专用（防后缀伪造）', () {
      // notexample.com 以 "example.com" 结尾，但不是 example.com 的子域。
      // 判定用 ".$kTestEmailDomain" 前缀点，所以这里应当是 true。
      expect(looksPublic('alice@notexample.com'), isTrue);
    });
  });
}
