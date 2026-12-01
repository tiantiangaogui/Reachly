import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:reachly_app/core/legal/legal_documents.dart';

/// 法律文本（用户协议 / 隐私政策）与登录前同意门的断言。
///
/// ## 这一组在防什么
///
/// 原来的登录页写着 `By continuing you agree to our Terms of Service and
/// Privacy Policy.` —— 纯文字、**点不开**，而且那两份文件在工程里当时
/// **根本不存在**。也就是说：要求用户同意两份看不到、也不存在的文件。
///
/// 现在两份全文都有了，登录页也真的拦人了（不勾选不能登录）。这一组断言
/// 守住三件容易再次退化的事：
///
///   1. **文本与版本号不能分家**。版本号决定「用户同意的是哪一版」，
///      它必须只有一处定义，且任何展示它的地方都引用常量。
///      分家之后改了正文忘改版本号，等于对外声称「条款没变」却改了条款。
///   2. **政策里的声明必须与代码一致**。「我们不会录音」这句话之所以能写，
///      是因为工程里确实没有录制能力 —— 这条要能自动发现有人加了录制，
///      否则政策会悄悄变成一句假话。
///   3. **同意门不能被绕开**。两个登录入口（Apple / 邮箱测试通道）都必须
///      过同一道检查，且勾选框**不得预勾选**（pre-ticked 在 GDPR 下
///      不构成有效同意）。
void main() {
  final String legal = _read('lib/core/legal/legal_documents.dart');
  final String signIn = _read('lib/features/auth/sign_in_page.dart');
  final String router = _read('lib/app/router.dart');
  final String settings = _read('lib/features/settings/settings_page.dart');
  final String store = _read('lib/core/repository/reachly_store.dart');
  final String providers = _read('lib/core/providers/reachly_providers.dart');
  final String account = _read('lib/core/services/account_service.dart');

  /// 剥掉注释，用于「不得出现 X」这类断言。
  ///
  /// ★ 必须剥注释：本项目习惯在注释里解释「原来这里有 X，已删除」，
  /// 直接搜原文会命中那句解释，得到与事实相反的结论。
  ///
  /// ⚠️ 只剥**整行注释**，不剥行尾的 `//`。原因是 `'https://host/...'`
  /// 里的 `//` 也在字符串里，按 `//` 截断行会把 URL 一起切掉 ——
  /// 下面那条「第三方主机必须被披露」的扫描就会永远扫不到东西（空转）。
  String code(String src) => src
      .replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');

  /// 逐行取真实代码行（跳过整行注释），用于上面那条主机扫描。
  Iterable<String> codeLines(String src) => src
      .split('\n')
      .where((String l) => !l.trimLeft().startsWith('//'));

  group('[法律] 版本号是唯一来源', () {
    test('kLegalVersion 只在 legal_documents.dart 里定义一次', () {
      final RegExp def = RegExp(r"const String kLegalVersion\s*=");
      expect(def.allMatches(legal).length, 1,
          reason: '版本号必须有且只有一个定义点');

      for (final MapEntry<String, String> e in <String, String>{
        'sign_in_page.dart': signIn,
        'router.dart': router,
        'settings_page.dart': settings,
      }.entries) {
        expect(
          // 三引号 raw 串：`r'...'` 里写 `\"` 会直接截断字符串
          // （raw 串不处理转义），这是本项目已经踩过两次的坑。
          RegExp(r'''["']1\.0["']''').hasMatch(code(e.value)),
          isFalse,
          reason: '${e.key} 里出现了硬编码的版本号字面量 —— '
              '版本升版时这里会被漏掉，用户会看到两个不同的版本号',
        );
      }
    });

    test('展示版本号的地方都引用常量', () {
      expect(settings.contains(r'v$kLegalVersion'), isTrue,
          reason: '设置页的法律分组应显示当前版本，便于用户核对');
      expect(signIn.contains('kLegalVersion') || legal.contains('kLegalVersion'),
          isTrue);
    });

    test('两份文档都带摘要与生效日期', () {
      expect(legal.contains('kLegalEffectiveDate'), isTrue);
      expect(RegExp(r"summary:\s*'").allMatches(legal).length, 2,
          reason: '用户协议与隐私政策各需要一个一句话摘要 —— '
              '第一屏全是术语的话，用户实际上什么也没读到');
    });

    test('两份文档的章节数达到实质内容量', () {
      // 章节太少通常意味着文本被大幅删减过，是「应付合规」的信号。
      final int sections = RegExp(r'LegalSection\(').allMatches(legal).length;
      expect(sections, greaterThanOrEqualTo(20),
          reason: '两份文档合计章节数异常偏少（当前 $sections），'
              '检查是不是被删成了空壳');
    });
  });

  group('[法律] 政策声明必须与代码一致', () {
    test('声称不录音 —— 工程里确实没有任何录制 API', () {
      // 这两句是政策里最硬的两条承诺，先把它们的存在钉住。
      expect(legal.contains('never recorded and never stored'), isTrue,
          reason: '隐私政策必须明确承诺不录音');
      expect(legal.contains('Reachly does not record calls'), isTrue,
          reason: '用户协议必须明确承诺不录音');

      // 再证明这句话是真的：遍历 lib/ 找录制能力的调用点。
      final List<String> recordingApis = <String>[
        'startRecording',
        'stopRecording',
        'AgoraMediaRecorder',
        'MediaRecorder',
        'startAudioRecording',
        'enableLocalVideoRecording',
        'recordingConfig',
        'onRecordingStateChanged',
        'MixedAudioRecording',
      ];
      final List<String> found = <String>[];
      for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        final String src = code(f.readAsStringSync());
        for (final String api in recordingApis) {
          if (src.contains(api)) found.add('$api @ ${f.path}');
        }
      }
      expect(found, isEmpty,
          reason: '隐私政策写明「never recorded」。工程里出现了录制 API：\n'
              '  ${found.join('\n  ')}\n'
              '要么撤掉录制能力，要么改掉政策里的承诺 —— 不能两边不一致');
    });

    test('声称不上传通讯录 —— 工程里确实没有通讯录依赖', () {
      expect(legal.contains('We do not read or upload your contacts'), isTrue);
      final String pubspec = _read('pubspec.yaml');
      for (final String pkg in <String>[
        'contacts_service',
        'flutter_contacts',
        'quick_actions',
      ]) {
        expect(pubspec.contains(pkg), isFalse,
            reason: 'pubspec 里出现了 $pkg，与「不上传通讯录」的声明冲突');
      }
    });

    test('★ lib/ 里真实请求的每个第三方主机都必须在政策里被披露', () {
      // 这条是本组里最有价值的：它是**自动**的。
      // 以后谁再加一个第三方 SDK / 图床 / 埋点，只要地址以字面量写在 lib/ 里，
      // 这条就会失败，逼着人把它写进政策 —— 而不是等到审核或用户投诉才发现。
      final Set<String> hosts = <String>{};
      final RegExp url = RegExp(r'https?://([a-zA-Z0-9._-]+)');
      for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        // 只取真实代码行：整行注释里的示例 URL 不是真实请求，
        // 拿它去要求披露就是假警报（而假警报比没有检查更糟）。
        // 注意这里**不能**按 `//` 截断行 —— `'https://...'` 里的 `//`
        // 会被一起切掉，导致扫描永远为空、这条断言静默空转。
        for (final String line in codeLines(f.readAsStringSync())) {
          for (final RegExpMatch m in url.allMatches(line)) {
            final String host = m.group(1)!;
            // 只登记 registrable 域名（末两段），子域不单列。
            final List<String> parts = host.split('.');
            hosts.add(parts.length >= 2
                ? '${parts[parts.length - 2]}.${parts[parts.length - 1]}'
                : host);
          }
        }
      }

      expect(hosts, isNotEmpty, reason: '一个外链都没扫到，说明这个断言已经空转失效');
      // 大小写不敏感：政策正文里写的是 "Cloudinary"、"Unsplash"，
      // 而这里扫出来的是小写域名。逐字符比对会全部判失败。
      final String legalLower = legal.toLowerCase();
      final List<String> undisclosed = hosts
          .where((String h) => !legalLower.contains(h.split('.').first))
          .toList();
      expect(undisclosed, isEmpty,
          reason: '这些第三方主机在代码里被真实请求，但隐私政策没有提到：'
              '$undisclosed\n'
              '请把它们写进「谁在帮我们运行 Reachly」那一节');
    });

    test('政策里给出联系邮箱，且与支持页一致', () {
      final String support = _read('lib/features/settings/support_page.dart');
      expect(legal.contains('kLegalContactEmail'), isTrue,
          reason: '法律文本必须给一个可用的联系方式');
      // 邮箱字面量只允许出现在两个地方：常量的定义，和支持页的展示。
      expect(
        RegExp(r"support@reachly\.app").allMatches(legal).length,
        1,
        reason: 'legal_documents.dart 里应只有常量定义那一处邮箱字面量',
      );
      expect(support.contains('support@reachly.app'), isTrue,
          reason: '支持页展示的邮箱必须与法律文本里的一致 —— '
              '两处不一致时，用户按协议上的地址写信会石沉大海');
    });

    test('★★ 正文里不得出现中文，也不得夹带内部注记', () {
      // 用户报过：「协议中有中文」。
      //
      // 原因是每条关键声明后面都跟着一句中文的 `[实现] ...` 注记
      // （指向对应代码位置，防止「声称不收集、代码里其实在收」）。
      // 那个纪律是好的，但注记**写在了字符串里** —— 于是：
      //   - 用户读到的隐私政策里出现 `[实现] FirebaseAuth / users/{uid}`；
      //   - 导出成 App Store 提交用的文件后更显眼。
      //
      // 现在注记都搬进了 `//` 注释，这条断言守住「不许再回到正文里」。
      // 断言直接对**渲染用的对象**做，而不是扫源码文本 ——
      // 扫源码的话，注释里的中文（本项目注释都是中文）会命中，
      // 于是要么误报、要么被迫写了剥注释的逻辑再自己出错。
      final RegExp cjk = RegExp(r'[　-〿一-鿿＀-￯]');
      for (final LegalDocument doc in <LegalDocument>[
        kTermsOfService,
        kPrivacyPolicy,
      ]) {
        final List<String> visible = <String>[doc.title, doc.summary];
        for (final LegalSection section in doc.sections) {
          visible.add(section.heading);
          for (final LegalBlock block in section.blocks) {
            if (block.isBullets) {
              visible.addAll(block.bullets);
            } else {
              visible.add(block.text);
            }
          }
        }
        expect(visible.length, greaterThan(20),
            reason: '正文条数太少，这条断言会假通过（取数逻辑坏了）');
        for (final String text in visible) {
          expect(cjk.hasMatch(text), isFalse,
              reason: '★ ${doc.id} 的正文里有中文：$text');
          expect(text.contains('[实现]'), isFalse,
              reason: '★ ${doc.id} 的正文里夹带了内部注记（注记只能写进注释）：$text');
        }
      }
    });

    test('注记仍然存在，只是搬进了注释（核对纪律没被顺手删掉）', () {
      // 反向守卫。上面那条要求「正文里没有注记」，很容易被理解成
      // 「注记没用、删掉吧」—— 那样就丢了「每句声明都能对应到代码」的纪律。
      // 所以这里确认它们还在，且形态是注释。
      final int asComment = RegExp(r'//\s*\[实现\]').allMatches(legal).length;
      expect(asComment, greaterThanOrEqualTo(8),
          reason: '注记从正文搬进注释后变少了 —— 有声明失去了代码对应物');
    });
  });

  group('[同意] 登录必须过同意门', () {
    test('两个登录入口都走 _guardConsent', () {
      // 断言的是**调用点**的形式，不是 `_guardConsent()` 这个串出现了几次 ——
      // 后者会把定义处也算进去，数量对不上就分不清是漏拦还是只是我数错。
      expect(RegExp(r'if \(!_guardConsent\(\)\) return;').allMatches(signIn).length,
          2,
          reason: 'Apple 登录与邮箱测试通道都必须过同一道检查。'
              '只拦一个的话，另一个就是绕过同意的后门');
    });

    test('同意记录在登录动作之前落库', () {
      final int guard = signIn.indexOf('if (!_guardConsent()) return;');
      final int accept = signIn.indexOf('acceptTerms()');
      final int apple = signIn.indexOf('AppleAuth.signIn()');
      expect(guard, greaterThan(-1));
      expect(accept, greaterThan(guard),
          reason: '先过门，再落同意记录');
      expect(apple, greaterThan(accept),
          reason: '落同意记录必须在发起登录之前 —— 否则会出现'
              '「账号已建好但同意还没写下来」的窗口');
    });

    test('★ 勾选框不得预勾选', () {
      expect(
        RegExp(r'bool _agreed = false;').hasMatch(signIn),
        isTrue,
        reason: '初始值必须是 false。预勾选（pre-ticked）在 GDPR 下'
            '不构成有效同意，也正好违背「让用户勾选后才能登录」本身',
      );

      // 预勾选最常见的实现方式就是「初始化时读一下历史同意记录」。
      // 用「不得引用 termsAccepted 做初值」把这条路堵掉。
      final int stateStart = signIn.indexOf('class _SignInPageState');
      final String stateClass = signIn.substring(stateStart);
      expect(
        stateClass.contains('termsAccepted'),
        isFalse,
        reason: '登录页不得读取 termsAccepted 来决定勾选框初值。'
            '历史同意记录用于留证与回显（隐私页），不是用来预填这个框的',
      );
    });

    test('未勾选时给的是明确提示，而不是把按钮置灰', () {
      // 文案已接入多语言（signInAgreeError）—— 判键名，不判英文原文，
      // 否则一加语言这条就假红。
      expect(
        signIn.contains('signInAgreeError') ||
            signIn.contains('Please agree to the Terms of Service'),
        isTrue,
        reason: '未勾选必须有明确文案说明要做什么',
      );
      expect(signIn.contains('_consentError'), isTrue,
          reason: '勾选框附近要有就地反馈，而不是只弹一个会消失的提示条');
    });

    test('勾选框在无障碍树里是个真正的 checkbox', () {
      expect(signIn.contains('Semantics('), isTrue);
      expect(signIn.contains('checked: checked'), isTrue,
          reason: '要暴露 checked 状态，读屏才知道它有没有勾上');
      expect(
        signIn.contains('signInAgreeA11y') ||
            signIn.contains("label: 'Agree to the Terms of Service and Privacy Policy'"),
        isTrue,
        reason: '图标本身没有文字，不显式给 label 的话读屏只会读出一个无名控件',
      );
    });

    test('★ 勾选框触达区不小于 44pt', () {
      final int row = signIn.indexOf('class _ConsentRow');
      expect(row, greaterThan(-1));
      final String body = signIn.substring(row);
      // 实测过的问题：只包住 20px 的图标时，无障碍树里这个 checkbox 节点的
      // 尺寸就是 29×20。20px 高的勾选框手指很容易点偏，而点偏的结果是
      // 「什么都没发生」—— 用户会以为界面坏了，而不是以为自己没点中。
      expect(body.contains('minHeight: 44'), isTrue,
          reason: '触达区必须撑到 44pt（Apple HIG 最小推荐值）');
    });
  });

  group('[同意] 记录、清除与回显', () {
    test('存的是版本号而不是 bool', () {
      expect(store.contains(r'_kTermsVersion'), isTrue);
      expect(store.contains(r'_kTermsAcceptedAt'), isTrue);
      expect(store.contains('Future<void> setTermsConsent(String version)'),
          isTrue,
          reason: '必须把「同意的哪一版」一起存下来；'
              '存 bool 表达不了「条款升版后要重新取得同意」');
    });

    test('删号时同意记录一并清除', () {
      final int clearAll = store.indexOf('Future<void> clearAll()');
      expect(clearAll, greaterThan(-1));
      final String body = store.substring(clearAll);
      expect(body.contains('_kTermsVersion'), isTrue,
          reason: '删号后还留着「某人曾在某时同意过」，既没有账号可归属，'
              '也与「删号即删除我们知道的关于你的一切」矛盾');
    });

    test('termsAcceptedAt 只在版本不同时才写（不能刷成最近一次登录）', () {
      expect(
        account.contains("existing?['termsVersion'] != termsVersion"),
        isTrue,
        reason: 'termsAcceptedAt 的语义是「第一次同意这一版的时间」，'
            '无条件覆盖会让这份记录失去证据价值',
      );
      expect(
        RegExp(r"snap\.data\(\)\?\['termsVersion'\]\s*==\s*version\)")
            .hasMatch(account),
        isTrue,
        reason: 'recordConsent 也必须先读后写，云端已是同一版就不覆盖',
      );
    });

    test('acceptTerms 已同意同一版时不重复写', () {
      final int fn = providers.indexOf('Future<void> acceptTerms()');
      expect(fn, greaterThan(-1), reason: 'acceptTerms 必须存在');
      final String body = providers.substring(fn, fn + 700);
      expect(body.contains('if (state.termsAccepted) return;'), isTrue,
          reason: '版本已一致就不该重写 —— 否则每次点勾都把接受时间刷成「刚刚」');
    });

    test('隐私页回显用户同意的版本与时间', () {
      final String privacy = _read('lib/features/settings/privacy_settings_page.dart');
      expect(privacy.contains('termsAcceptedAtMs'), isTrue,
          reason: '同意记录必须有用户可见的出口 —— '
              '否则那两份记录就只是我们单方面留下的数据');
    });
  });

  group('[入口] 两份全文在设置页与登录页都可达', () {
    test('路由已注册且不在任何登录态分支里', () {
      for (final String path in <String>[
        "'/settings/terms'",
        "'/settings/privacy-policy'",
      ]) {
        expect(router.contains('path: $path'), isTrue,
            reason: '路由 $path 未注册');
      }
      // 登录页要能打开它们 —— 用户正是在「还没同意」的时刻最需要读全文。
      // 一旦这两条路由挂进需要登录的分支，那个入口就会变成点不开的死链。
      expect(signIn.contains("context.push('/settings/terms')"), isTrue,
          reason: '登录页的用户协议链接必须真的能打开');
      expect(signIn.contains("context.push('/settings/privacy-policy')"), isTrue,
          reason: '登录页的隐私政策链接必须真的能打开');
    });

    test('登录页不再只有一句点不开的文字', () {
      expect(
        // ★ 走 code()：那句原文现在**以注释形式存在**于 _ConsentRow 的
        // 说明里（「原来这里是 …」）。直接搜原文会命中我自己的解释，
        // 得到与事实相反的结论 —— 这个坑本项目已经踩过。
        code(signIn).contains('By continuing you agree to our Terms of Service'),
        isFalse,
        reason: '原来那句纯文字说明已被可点的勾选行取代。'
            '它要求用户同意两份看不到也点不开的文件',
      );
    });

    test('设置页有独立的 Legal 分组', () {
      expect(
        settings.contains('settingsLegal') ||
            settings.contains("SectionLabel('Legal')"),
        isTrue,
      );
      expect(settings.contains("context.push('/settings/terms')"), isTrue);
      expect(settings.contains("context.push('/settings/privacy-policy')"), isTrue);
    });

    test('隐私与数据页指向两份全文', () {
      final String privacy = _read('lib/features/settings/privacy_settings_page.dart');
      expect(privacy.contains('LegalTextLink'), isTrue,
          reason: '摘要页必须给出通往全文的路径，而不是只留一个邮箱');
      expect(privacy.contains("'/settings/privacy-policy'"), isTrue);
      expect(privacy.contains("'/settings/terms'"), isTrue);
    });

    test('年龄门第一次提到数据处理的地方就能点开全文', () {
      final String ageGate = _read('lib/features/onboarding/age_gate_page.dart');
      expect(ageGate.contains("context.push('/settings/privacy-policy')"), isTrue,
          reason: '年龄门是流程里第一次提到数据如何处理的地方，'
              '原来那句「去设置页找」等于没有入口');
    });
  });
}

String _read(String relative) {
  final File f = File(relative);
  if (!f.existsSync()) {
    throw StateError('读不到文件：${f.absolute.path}');
  }
  return f.readAsStringSync();
}
