import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 上架文案里**引用工程数据**的那些数字，必须与工程一致。
///
/// ## 这一组在防什么
///
/// App Store 清单里的每个数字都是一个对客承诺，而它们全都来自配置文件：
/// 「22 枚徽章」「10 类任务」「5 个等级段位」…… 这些数字**不会自己跟着代码变**。
/// 有人往 `achievements.json` 加一枚成就、或者把连击加成从 1.5 改成 1.3，
/// 清单就变成了一句假话 —— 而描述与实物不符属 Guideline 2.3.1，是高频拒审原因。
///
/// 所以：**凡是在 App Store 文案里出现过的数字，都在这里钉一次。**
/// 改配置导致本文件失败时，正确做法是**同时改清单**，不是改断言。
///
/// ## 为什么断言的是「文案里有这个数字」而不是「配置等于某值」
///
/// 配置本来就该能改。真正要守的不变量是「文案与配置一致」，所以这里
/// **从配置读出真值，再去文案里找它** —— 这样改配置会让测试失败并指出
/// 文案哪句过期了，而不是笼统地说「配置变了」。
void main() {
  late String spec; // 产品设计说明书全文
  late String listing; // 只取 §16 上架资料包那一章
  late String tasksJson;
  late String achievementsJson;

  setUpAll(() {
    spec = _read('docs/product-design-spec.md');
    tasksJson = _read('reachly_app/assets/config/tasks.json');
    achievementsJson = _read('reachly_app/assets/config/achievements.json');

    final int start = spec.indexOf('## 16. 上架资料包');
    final int end = spec.indexOf('## 附录：相关文件索引');
    if (start < 0 || end < 0) {
      throw StateError('找不到 §16 上架资料包 或 附录 —— 文档结构被改动了');
    }
    listing = spec.substring(start, end);
  });

  group('[清单] 引用的数字必须等于配置真值', () {
    test('徽章数：22 枚（含 1 枚隐藏）', () {
      final RegExp re = RegExp(r'"code"\s*:\s*"([a-z0-9_]+)"');
      final int total = re.allMatches(achievementsJson).length;
      final int hidden =
          RegExp(r'"hidden"\s*:\s*true').allMatches(achievementsJson).length;

      expect(total, 22, reason: '成就数量变了 —— 记得同步改清单与徽章资源');
      expect(listing.contains('22 badges'), isTrue,
          reason: '清单里应写 $total 枚徽章；若已改配置请同步改文案');
      // 「incl. one that nobody has found yet」对应隐藏成就，数量变了这句话就不成立
      expect(hidden, 1, reason: '隐藏成就数量变了，清单里"one secret"的说法要跟着改');
      expect(listing.contains('nobody has found yet'), isTrue);
    });

    test('任务类型数：10 类', () {
      final int count = RegExp(r'"quest_id"').allMatches(tasksJson).length;
      expect(count, 10, reason: '任务模板数量变了 —— 清单里"10 quest types"要跟着改');
      expect(listing.contains('$count quest types'), isTrue);
    });

    test('等级段位：5 档（bronze…diamond）', () {
      final int tiers = RegExp(r'"tier"\s*:\s*"').allMatches(achievementsJson).length;
      expect(tiers, 5);
      expect(listing.contains('$tiers level tiers'), isTrue);
      // 清单把五档逐个列了出来，逐个校验
      for (final String t in <String>[
        'Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond',
      ]) {
        expect(listing.contains(t), isTrue, reason: '清单少了段位 $t');
      }
    });

    test('关系等级：5 级（Acquaintance → Soul Bond）', () {
      // BondLevel 枚举的直接来源；这里数枚举项而不是数文案里的词，
      // 因为文案只提了首尾两级。
      final String model = _read('reachly_app/lib/core/models/friend.dart');
      final RegExp enumRe = RegExp(r'enum BondLevel\s*\{([^}]*)\}');
      final RegExpMatch? m = enumRe.firstMatch(model);
      expect(m, isNotNull, reason: '找不到 BondLevel 枚举');
      final int levels = m!.group(1)!.split(',').where((s) => s.trim().isNotEmpty).length;
      expect(levels, 5);
      expect(listing.contains('$levels friendship levels'), isTrue);
      expect(listing.contains('Acquaintance'), isTrue);
      expect(listing.contains('Soul Bond'), isTrue);
    });

    test('连击加成：7 天 1.5×、30 天 2.0×', () {
      expect(RegExp(r'"gte_7"\s*:\s*1\.5').hasMatch(tasksJson), isTrue,
          reason: '配置里 gte_7 不再是 1.5 —— 清单"1.5x rewards from day 7"要改');
      expect(RegExp(r'"gte_30"\s*:\s*2\.0').hasMatch(tasksJson), isTrue,
          reason: '配置里 gte_30 不再是 2.0 —— 清单"2x from day 30"要改');
      expect(listing.contains('1.5x rewards from day 7'), isTrue);
      expect(listing.contains('2x from day 30'), isTrue);
    });

    test('提醒上限与勿扰时段', () {
      expect(RegExp(r'"default_daily_push_limit"\s*:\s*2').hasMatch(tasksJson), isTrue);
      expect(RegExp(r'"start_hour"\s*:\s*23').hasMatch(tasksJson), isTrue);
      expect(RegExp(r'"end_hour"\s*:\s*7').hasMatch(tasksJson), isTrue);
      expect(listing.contains('capped at 2 a day'), isTrue);
      expect(listing.contains('11pm to 7am'), isTrue);
    });

    test('任务判定门槛（摄像头比例 / 同对人上限）', () {
      expect(RegExp(r'"camera_on_ratio_min"\s*:\s*0\.5').hasMatch(tasksJson), isTrue,
          reason: '摄像头比例改了 —— 清单里"camera on for most of the call"要跟着改');
      expect(RegExp(r'"same_pair_daily_limit"\s*:\s*2').hasMatch(tasksJson), isTrue);
      expect(listing.contains('camera needs to be on'), isTrue);
      expect(listing.contains('limit on how often the same pair'), isTrue);
    });
  });

  group('[清单] 无内购的声明必须与工程一致', () {
    test('已声明无内购，且工程里确实没有内购', () {
      // 声明
      expect(listing.contains('no in-app purchases'), isTrue,
          reason: '审核备注里必须写明无内购，免得审核员去找一个不存在的购买页');
      expect(listing.contains('There is nothing to buy inside the app'), isTrue);
      // 事实
      final String pubspec = _read('reachly_app/pubspec.yaml');
      for (final String pkg in <String>['in_app_purchase', 'store_kit', 'flutter_inappwebview']) {
        expect(pubspec.contains(pkg), isFalse,
            reason: 'pubspec 出现了 $pkg，但清单声明"无内购" —— 两边必须统一');
      }
    });

    test('Ember 不可用钱买 —— 工程里确实没有任何购买入口', () {
      expect(listing.contains('Ember cannot be purchased with money'), isTrue);
      expect(listing.contains('earned only by completing calls'), isTrue);
      final String account = _read('reachly_app/lib/core/services/account_service.dart');
      final String cloud = _read('reachly_app/lib/core/services/cloudinary_service.dart');
      expect(account.contains('purchase'), isFalse);
      expect(cloud.contains('purchase'), isFalse);
    });
  });

  group('[清单] 隐私相关的声明必须与工程一致', () {
    test('不收集定位 / 不读通讯录，与依赖和 plist 一致', () {
      expect(listing.contains('We do not read your contacts'), isTrue);
      expect(listing.contains('We do not collect your location'), isTrue);
      expect(listing.contains('We do not track you across other apps'), isTrue);

      final String pubspec = _read('reachly_app/pubspec.yaml');
      for (final String pkg in <String>[
        'contacts_service', 'flutter_contacts', 'geolocator', 'permission_handler',
      ]) {
        expect(pubspec.contains(pkg), isFalse,
            reason: '依赖里出现 $pkg，与清单的隐私声明冲突');
      }
      final String plist = _read('reachly_app/ios/Runner/Info.plist');
      expect(plist.contains('NSContactsUsageDescription'), isFalse);
      expect(plist.contains('NSLocation'), isFalse);
    });

    test('不录音 —— 与工程里零录制 API 一致', () {
      expect(listing.contains('never record your calls'), isTrue);
      // 与 legal_consent_probe_test 用同一批判据，这里只做清单侧的呼应
      final List<String> apis = <String>[
        'startRecording', 'AgoraMediaRecorder', 'startAudioRecording',
      ];
      final String rtc = _read('reachly_app/lib/core/services/rtc_service.dart');
      for (final String a in apis) {
        expect(rtc.contains(a), isFalse, reason: 'rtc_service 出现录制 API $a');
      }
    });
  });

  group('[清单] ★ 无远程推送这个事实必须被写出来', () {
    test('授权就绪：工程没有 FCM', () {
      final String pubspec = _read('reachly_app/pubspec.yaml');
      expect(pubspec.contains('firebase_messaging'), isFalse,
          reason: '一旦接入 FCM，清单里"you will both need Reachly open"就要删掉');
      final String ios = _read('reachly_app/lib/core/services/notification_service.dart');
      expect(ios.toLowerCase().contains('fcm'), isFalse);
    });

    test('清单里如实写了「双方都要开着 App」', () {
      // 这是产品事实，不是文案偏好：不写，用户会以为它像电话一样能响铃，
      // 进而在评论里说「根本打不通」。装上 FCM 之前不许删。
      expect(listing.contains('You will both need Reachly open'), isTrue,
          reason: '没有远程推送就必须告知：对方 App 没运行时代打不进来');
    });
  });

  group('[清单] P0 阻塞项必须在文档里被点名', () {
    test('测试登录通道被点名', () {
      final String emailAuth = _read('reachly_app/lib/core/services/email_auth.dart');
      final bool enabled = emailAuth.contains('kEnableEmailLogin = true');
      // 文档必须始终把它列为阻塞项 —— 无论开关当前是什么状态，
      // 因为「关闭它」是提交前的必做动作。
      expect(spec.contains('kEnableEmailLogin'), isTrue,
          reason: '§16.0 必须点名这个阻塞项');
      if (enabled) {
        expect(spec.contains('P0-1'), isTrue,
            reason: '开关当前为 true，文档必须明确标为 P0 阻塞项');
      }
    });

    test('域名 / 邮箱不可达被点名', () {
      expect(spec.contains('MX'), isTrue,
          reason: '§16.0 必须写明邮箱不可达这件事及其证据');
    });

    test('年龄分级新五级制被点名', () {
      expect(spec.contains('13+'), isTrue);
      expect(spec.contains('16+'), isTrue);
      // 旧档位必须被明确标注为已取消，否则读者会照旧写法提交
      expect(spec.contains('已取消') || spec.contains('已失效'), isTrue,
          reason: '必须说明 12+ / 17+ 已取消，否则会按旧制填写');
    });
  });
}

String _read(String relative) {
  final File f = File(relative);
  if (!f.existsSync()) {
    // 测试的工作目录是 reachly_app/，所以仓库根目录用 ../ 前缀。
    final File alt = File('../$relative');
    if (alt.existsSync()) return alt.readAsStringSync();
    throw StateError('读不到文件：${f.absolute.path}');
  }
  return f.readAsStringSync();
}
