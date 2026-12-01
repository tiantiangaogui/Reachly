import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 头像链路的源码断言。
///
/// ## 为什么这些约束值得一条测试
///
/// 头像要跨设备、还要让**好友**看得见，而 `users/{uid}` 是仅本人可读的。
/// 于是同一份数据必须在两个地方各存一份（权威 + 冗余），两处各有各的
/// 写法约束。项目里已经因为「写法退化」踩过两次同类坑：
///
///   1. `invite_codes` 的昵称回填写成 `merge: true` → Web 端退化成整文档
///      替换 → 把 `uid`/`code` 抹掉 → 加好友**永久失败且无报错**。
///   2. `friendships.names` 若整字段覆盖 → 对方那一项名字消失。
///
/// 这两条现在都有 `friends_sync_semantics_test.dart` 看着。本文件盯的是
/// 头像侧新增的同类风险：**改一个字段不能顺手把别的字段带走**。
///
/// 断言全部基于**源码文本**而非行为：这些坑的共性是「语法完全合法、
/// 编译通过、运行时静默出错」，只有读源码形态才能提前拦住。
void main() {
  final String service = _read('lib/core/services/account_service.dart');
  final String providers =
      _read('lib/core/providers/reachly_providers.dart');
  final String profile = _read('lib/features/profile/profile_page.dart');
  final String settings = _read('lib/features/settings/settings_page.dart');
  final String router = _read('lib/app/router.dart');
  final String store =
      _read('lib/core/repository/reachly_store.dart');
  final String editProfile =
      _read('lib/features/profile/edit_profile_page.dart');
  final String shell = _read('lib/features/home/home_shell.dart');

  group('[头像] 写 users/{uid} 的方式不许退化成「整文档替换」', () {
    test('updateAvatarUrl 必须显式带上要保留的字段（uid）', () {
      final String body = _methodBody(service, 'Future<bool> updateAvatarUrl(');
      expect(body, isNotEmpty, reason: '找不到 updateAvatarUrl 方法体');

      // 判据：方法体里的 set(...) 必须同时含 avatarUrl 与 uid。
      // 只写 {avatarUrl: ...} + merge:true 的话，Web 端会把 nickname /
      // inviteCode 一起抹掉 —— 用户改个头像回来发现邀请码没了。
      expect(
        body.contains("'avatarUrl'"),
        isTrue,
        reason: 'updateAvatarUrl 没写 avatarUrl 字段',
      );
      expect(
        body.contains("'uid'"),
        isTrue,
        reason: 'updateAvatarUrl 没有带上 uid —— 在 Web 端 merge:true 会'
            '退化成整文档替换，nickname/inviteCode 会被抹掉',
      );
    });

    test('改昵称的方法同样要带上 uid（既有约束，防止被顺手改坏）', () {
      final String body = _methodBody(service, 'Future<bool> updateNickname(');
      expect(body, isNotEmpty);
      expect(body.contains("'uid'"), isTrue);
      expect(body.contains("'nickname'"), isTrue);
    });

    test('头像同步到好友关系用的是「点号子字段」，不是整个 avatars 字段', () {
      final String body =
          _methodBody(providers, 'Future<void> _propagateNameToFriends(');
      expect(body, isNotEmpty, reason: '找不到 _propagateNameToFriends');

      // names.$self 是关键：写成 'names': {self: name} 会让对方的条目消失。
      expect(
        RegExp(r"'names\.\$self'").hasMatch(body),
        isTrue,
        reason: '昵称同步必须用 `names.<uid>` 这种点号子字段键；'
            '写成整个 names map 会把对方那一项覆盖掉',
      );
    });
  });

  group('[头像] 好友侧的冗余副本必须被真的读出来', () {
    test('fetchFriends 构造 Friend 时传了 avatarUrl', () {
      final String body = _methodBody(
        service,
        'static Future<FriendsFetchResult> fetchFriends(',
      );
      expect(body, isNotEmpty, reason: '找不到 fetchFriends');

      // 这正是「头像功能存在但永远不显示」的根因形态：
      // Friend.avatarUrl 字段一直在，构造时却没人传它 → 恒为空串。
      expect(
        RegExp(r'avatarUrl\s*:').hasMatch(body),
        isTrue,
        reason: 'fetchFriends 构造 Friend 时没传 avatarUrl —— '
            '这会让好友头像永远是占位人像',
      );
      expect(
        body.contains("'avatars'"),
        isTrue,
        reason: 'fetchFriends 没有从关系文档读 avatars 冗余副本',
      );
    });

    test('建关系时把头像一并写进 avatars 冗余字段', () {
      final String body =
          _methodBody(service, 'static Future<AddFriendResult> addFriendByCode(');
      expect(body, isNotEmpty);
      expect(
        body.contains("'avatars'"),
        isTrue,
        reason: 'addFriendByCode 没写 avatars —— 新加的好友看不到我的头像',
      );
    });

    test('删号时把 avatars 里自己那一项摘掉（与 names 同等对待）', () {
      final String body =
          _methodBody(service, 'static Future<void> deleteMyAccountData(');
      expect(body, isNotEmpty);
      expect(
        body.contains("'avatars'"),
        isTrue,
        reason: '删号没清理 avatars —— 关系文档里会留下指向已删账号的头像',
      );
    });
  });

  group('[头像] 本地缓存与云端状态的合并方向', () {
    test('同步好友时头像以云端为准，但云端为空不清本地', () {
      final String body = _methodBody(
        providers,
        'Future<FriendSyncOutcome> syncFriendsFromCloud(',
      );
      expect(body, isNotEmpty);
      expect(body.contains('avatarUrl'), isTrue,
          reason: 'syncFriendsFromCloud 里没有出现 avatarUrl —— '
              '好友头像根本没从云端合并进来');

      // 期望形态：avatarUrl: r.avatarUrl.isNotEmpty ? ... : local.avatarUrl
      // 直接写 avatarUrl: r.avatarUrl 的话，任何一次「云端还没同步到
      // 对方新头像」的刷新都会把已经显示出来的头像擦掉。
      //
      // ⚠️ 断言里必须容忍换行：`avatarUrl:` 与 `r.avatarUrl` 之间
      // 隔着缩进甚至一整行，用单行正则会漏判（这个测试自己踩过）。
      final bool guarded = RegExp(
        r'avatarUrl\s*:\s*\n?\s*r\.avatarUrl\.isNotEmpty',
      ).hasMatch(body);
      expect(
        guarded,
        isTrue,
        reason: '头像合并要写成「云端非空才覆盖，否则保留本地」；'
            '直接用云端值会让头像在一次刷新后闪没',
      );
    });

    test('登录后只在云端头像非空时才刷本地缓存', () {
      final String body =
          _methodBody(providers, 'Future<void> completeSignIn(');
      expect(body, isNotEmpty);
      expect(
        body.contains('profile.avatarUrl.isNotEmpty'),
        isTrue,
        reason: '登录回填头像必须先判非空；用空值覆盖会让本地已有的头像消失',
      );
    });

    test('本地仓库有 avatar_url 键', () {
      expect(
        store.contains("'reachly.avatar_url'"),
        isTrue,
        reason: '本地没有 avatar 缓存键 → 冷启动第一帧画不出头像',
      );
    });
  });

  group('[设置] 重复项已经收敛到设置页', () {
    test('个人页不再直接挂 Notifications / Privacy & Data', () {
      // 个人页应该只剩两个入口：Edit profile + Settings。
      // 一旦有人把重复行加回去，用户又要在两个页面之间猜。
      expect(
        profile.contains("context.push('/settings/notifications')"),
        isFalse,
        reason: '个人页又出现了指向通知设置的重复行 —— 应在设置页里',
      );
      expect(
        profile.contains("context.push('/settings/privacy')"),
        isFalse,
        reason: '个人页又出现了指向隐私设置的重复行 —— 应在设置页里',
      );
      expect(
        profile.contains("context.push('/settings')"),
        isTrue,
        reason: '个人页必须保留唯一的 Settings 入口',
      );
    });

    test('设置页包含剩余的设置入口', () {
      for (final String route in <String>[
        '/settings/availability',
        '/settings/blocked',
        '/settings/support',
        '/settings/delete',
        '/profile/edit',
      ]) {
        expect(
          settings.contains("context.push('$route')"),
          isTrue,
          reason: '设置页缺少入口：$route —— 它必须在这里可达',
        );
      }
    });

    test('★ 已移除的两项不得回来；Privacy & Data 为合规有意恢复', () {
      // 2026-09-22：用户要求从设置页移除 Notifications / Do Not Disturb /
      // Privacy & Data 三行。
      //
      // 2026-11-26 **有意恢复其中一项**：Friends ▸ Online 上线后，必须给用户
      // 一个**可达的**「可被发现」开关 —— 否则等于"默认对所有人可见且关不掉"，
      // 这是实打实的合规缺口。所以 Privacy & Data 回到设置页，
      // 并且它内部那个开关必须真的存在（见 privacy_discoverable_probe_test）。
      // Notifications / Do Not Disturb 仍然不恢复：对应功能已下线。
      //
      // ⚠️ 断言前必须剥掉注释（本项目踩过多次：源码断言要判代码，不能判注释）。
      final String pageOnly = _stripComments(_settingsPageOnly(settings));
      for (final String route in <String>['/settings/notifications']) {
        expect(pageOnly.contains("context.push('$route')"), isFalse,
            reason: '★ 设置首页又出现了 $route 的入口 —— 该项已被移除');
      }
      for (final String label in <String>["'Notifications'", "'Do Not Disturb'"]) {
        expect(pageOnly.contains('label: $label'), isFalse,
            reason: '★ 设置首页又出现了 $label 这一行 —— 该项已被移除');
      }

      // 反向：Privacy & Data 必须在，且指向真正带开关的那一页。
      // 文案已接入多语言（`l10n.settingsPrivacy`）—— 这里断言**键名**，
      // 不判英文原文，否则一切换语言这条就假红。
      expect(
        pageOnly.contains('l10n.settingsPrivacy') ||
            pageOnly.contains("label: 'Privacy & Data'"),
        isTrue,
        reason: '「可被发现」的 opt-out 必须从设置页可达',
      );
      expect(pageOnly.contains("context.push('/settings/privacy')"), isTrue,
          reason: 'Privacy & Data 必须链到带开关的隐私设置页');

      // 作用域自检：取成空串的话上面全是假通过。
      expect(
        pageOnly.contains('l10n.settingsAvailability') ||
            pageOnly.contains("label: 'Availability'"),
        isTrue,
        reason: '作用域取错了：设置首页本该还留着 Availability',
      );
    });

    test('通知设置整页已移除：免打扰开关在任何地方都不再存在', () {
      // 2026-09-22：设置首页的入口先被移除（用户要求），随后整页也删掉了
      // —— 因为它已经没有任何入口，是死代码。
      //
      // ⚠️ 这条断言**翻转**了自己的前身。前身是「DND 真开关只存在于通知页」；
      // 页面删掉之后，那条会红（开关确实不存在了）。
      final String pageOnly = _stripComments(_settingsPageOnly(settings));
      expect(RegExp(r'Do Not Disturb').hasMatch(pageOnly), isFalse,
          reason: '★ 设置首页不该出现 Do Not Disturb');
      expect(RegExp(r'Switch\.adaptive\(').hasMatch(pageOnly), isFalse,
          reason: '设置首页不该有开关行（它只剩 Availability / Blocked accounts）');

      // 整页与它的路由都必须消失 —— 只删一半会留下「路由指向不存在的页面」。
      expect(settings.contains('NotificationSettingsPage'), isFalse,
          reason: '★ 通知设置页又出现了 —— 它已无入口，属于死代码');
      expect(router.contains("'/settings/notifications'"), isFalse,
          reason: '★ 通知设置路由又出现了 —— 没有页面会承接它');
    });

    test('编辑资料页有路由且可到达', () {
      expect(
        router.contains("path: '/profile/edit'"),
        isTrue,
        reason: '/profile/edit 路由缺失 —— 头像与昵称都改不了',
      );
    });
  });

  group('[头像] 上传通道是无签名直传（不携带 API Secret）', () {
    final String cloud =
        _read('lib/core/services/cloudinary_service.dart');

    test('只用 upload_preset，不出现 api_key / api_secret / signature', () {
      expect(cloud.contains("'upload_preset'"), isTrue);
      for (final String forbidden in <String>[
        'api_secret',
        'api_key',
        'signature',
      ]) {
        expect(
          cloud.contains(forbidden),
          isFalse,
          reason: '无签名直传里不该出现 $forbidden —— 密钥绝不能进客户端',
        );
      }
    });

    test('cloud name / preset 走 dart-define，不硬编码在逻辑里', () {
      expect(cloud.contains('String.fromEnvironment'), isTrue);
    });
  });

  group('[编辑资料] 必须有明确的保存动作', () {
    test('页面里有 Save 按钮，且是真的提交入口', () {
      expect(
        editProfile.contains('editSave') || editProfile.contains("'Save'"),
        isTrue,
        reason: '编辑资料页没有 Save 按钮 —— 用户改完不知道存没存（这是本轮报障之一）',
      );
      // 按钮必须挂在 _save 上，不能只是一个装饰性的 Text。
      expect(
        editProfile.contains('onPressed: _saving ? null : _save'),
        isTrue,
        reason: 'Save 按钮没有绑定 _save',
      );
    });

    test('昵称不再「失焦即提交」，改字只刷新按钮态', () {
      // 第一版是 onEditingComplete / onSubmitted 直接提交，用户改一个字
      // 就触发一次云端写入，完全失去「我改了什么」的控制感。
      expect(
        editProfile.contains('onEditingComplete:') ||
            editProfile.contains('onSubmitted:'),
        isFalse,
        reason: '昵称又变回「失焦即提交」了 —— 提交应统一走 Save',
      );
      expect(
        editProfile.contains('onChanged: (_) => setState(() {})'),
        isTrue,
        reason: 'onChanged 应该只用来刷新按钮态，不做提交',
      );
    });

    test('选图失败必须让用户看见，不能静默 return', () {
      // ★ 这条是本轮排查最大的障碍：第一版写的是
      //     on Object { return; }
      // 把「选择器根本打不开」也一起吞掉了，表现是点了毫无反应、
      // 控制台也没有任何线索。
      final String body = _methodBody(editProfile, 'Future<void> _pickAvatar(');
      expect(body, isNotEmpty, reason: '找不到 _pickAvatar');

      expect(
        body.contains('_toast('),
        isTrue,
        reason: '_pickAvatar 的失败分支没有提示用户 —— 静默失败无法排查',
      );
      // 裸的「catch 后立刻 return」不许再出现。
      expect(
        RegExp(r'on Object\s*\{[^}]*return;\s*\}').hasMatch(body),
        isFalse,
        reason: '捕获异常后直接 return 会把真实故障吞掉',
      );
    });

    test('Web 端不传 maxWidth/maxHeight/imageQuality', () {
      // 插件文档明说这三个参数在 Web 上会被静默忽略，且会走进它自带的
      // canvas 缩放器 —— 多绕一层我们控制不到的代码没有收益。
      expect(
        editProfile.contains('kIsWeb'),
        isTrue,
        reason: '选图参数没有按平台分支，Web 端会白绕一层 canvas 缩放',
      );
    });
  });

  group('[底栏] 只有图标、且垂直居中', () {
    test('导航项不再渲染可见文字', () {
      expect(
        RegExp(r'Text\(\s*item\.label').hasMatch(shell),
        isFalse,
        reason: '底栏又把 label 渲染成可见文字了（要求只保留图标）',
      );
    });

    test('label 仍然保留给无障碍（只是不显示）', () {
      // 图标没有文字之后，读屏软件和语义树都只能靠 semanticLabel 认出
      // 这几个 tab。删掉 label 字段就等于让底栏对无障碍用户不可用。
      expect(
        shell.contains('semanticLabel') || shell.contains('Semantics('),
        isTrue,
        reason: '底栏去掉文字后没有补无障碍标签',
      );
      expect(
        shell.contains('label: item.label') ||
            shell.contains('label: item.label,'),
        isTrue,
        reason: '底栏的语义标签没有接上 _TabItem.label',
      );
    });

    test('图标用 Center 撑满整格，不是顶在底部', () {
      // 第一版是 Column(mainAxisAlignment: end)，文字去掉后图标贴底、
      // 上方留一大片空白。判据：_buildTab 里必须用 Center 而不是 end 对齐。
      final String body = _methodBody(shell, 'Widget _buildTab(');
      expect(body, isNotEmpty, reason: '找不到 _buildTab');
      expect(
        body.contains('Center('),
        isTrue,
        reason: '_buildTab 没有把图标居中',
      );
      expect(
        RegExp(r'MainAxisAlignment\.end').hasMatch(body),
        isFalse,
        reason: '_buildTab 又把内容顶到底部了 —— 没有文字之后会显得没对齐',
      );
    });
  });

  group('[头像] 上传 public_id 必须唯一（否则上传静默失效）', () {
    // ★ 这一组锁的是一个**只在云端行为上体现**的缺陷，2026-09-22 实测：
    //
    //   `public_id` 已存在时，Cloudinary **不覆盖、不报错**，直接返回那个
    //   已存在的资源（HTTP 200、version 不变、尺寸/字节数都是旧图的）。
    //   于是：
    //     - 上传静默变成空操作，用户永远换不掉头像；
    //     - 更糟的是第一版把 filename 写死成 'avatar.jpg'，而 Cloudinary
    //       在没有 public_id 时**用文件名当 public_id** —— 所有用户都落在
    //       `reachly/avatars/avatar` 上，B 解析到的头像其实是 A 的照片。
    //       这是隐私问题，不只是显示问题。
    //
    //   实测证据：`_verify/probe_publicid_collision.py`。
    //   这两条断言把「必须给唯一 public_id」钉死在源码上。
    final String cloud =
        _read('lib/core/services/cloudinary_service.dart');

    test('uploadAvatar 要求显式传入 publicId，且真的发给 Cloudinary', () {
      expect(
        cloud.contains('required String publicId'),
        isTrue,
        reason: 'publicId 必须是必填参数 —— 可选就意味着有人会不传，'
            '而「不传」的后果是所有用户共用一张头像',
      );
      expect(
        cloud.contains("fields['public_id'] = publicId.trim()"),
        isTrue,
        reason: 'public_id 没有被发出去，Cloudinary 会回落到用 filename 当 id',
      );
    });

    test('publicId 为空时直接失败，不许落进「共用」路径', () {
      expect(
        cloud.contains('if (publicId.trim().isEmpty) return null;'),
        isTrue,
        reason: '空 public_id 必须失败。放行它等于写进那个所有人共用的路径',
      );
    });

    test('调用方传的是「uid + 时间戳」，保证每次上传都唯一', () {
      final String body = _methodBody(
        providers,
        'Future<bool> updateAvatarUrl(',
      );
      expect(body, isNotEmpty, reason: '找不到 updateAvatarUrl');
      // ⚠️ 用双引号 raw 字符串：单引号 raw 串里的 `\'` 不会被转义，
      // 那个 `'` 会直接把字符串截断（编译期报 "String starting with ' must end with '"）。
      expect(
        RegExp(r"publicId:\s*'\$\{?uid\}?_\$\{?DateTime\.now\(\)")
            .hasMatch(body),
        isTrue,
        reason: 'public_id 必须由 uid 与时间戳拼成：'
            'uid 保证归属可辨、时间戳保证每次唯一（也顺带绕开浏览器缓存）',
      );
      // 没有 uid 就不能上传 —— 否则会退化成「所有人共用」。
      expect(
        body.contains('if (uid.isEmpty) return false;'),
        isTrue,
        reason: '缺 uid 时必须拒绝上传，而不是回落到某个固定 public_id',
      );
    });

    test('uid 必须取自 AccountService.currentUid，不是 state.userId', () {
      // ★ 实测踩过：`state.userId` 是**本地缓存**那份，要等用户走完登录流程
      //   才写入；而 `main()` 里的 `connectCloud()` 早就会给浏览器匿名登录，
      //   于是 `FirebaseAuth.currentUser` 有值、`state.userId` 却是空串。
      //   用它做判断会把上传整个卡死（浏览器新开、未走登录流程时头像存不下去）。
      //   用 currentUid 还顺带保证 public_id 前缀与写入 users/{uid} 的 uid 同源。
      final String body = _methodBody(
        providers,
        'Future<bool> updateAvatarUrl(',
      );
      expect(
        body.contains('AccountService.currentUid'),
        isTrue,
        reason: 'uid 必须取自 AccountService.currentUid（与云端文档路径同源）',
      );
      expect(
        RegExp(r'final String uid = state\.userId').hasMatch(body),
        isFalse,
        reason: '不得用 state.userId 判断 —— 它在未走登录流程时是空的，'
            '会直接把上传卡死',
      );
    });

    test('不得把 filename 当成身份（旧的写法要留案卷）', () {
      // filename 只影响 Cloudinary 侧的展示名，不许再用它承载任何语义。
      expect(
        cloud.contains("String filename = 'avatar.jpg'"),
        isTrue, // 参数还在（multipart 需要一个文件名），但——
      );
      // ——判据是：它**不能**被用在 public_id 相关逻辑里。
      final String body =
          _methodBody(cloud, 'Future<String?> uploadAvatar(');
      expect(
        RegExp(r"fields\['public_id'\]\s*=\s*filename").hasMatch(body),
        isFalse,
        reason: 'public_id 绝不能取自 filename —— 那会让所有上传撞到同一个 id',
      );
    });
  });

  group('[构建] Web 插件注册文件不能是过期的', () {
    // ★ 这一组锁的是一个**构建期**故障，本轮实测踩到：
    //   加了 image_picker 之后构建/部署/单测全绿，但产物里根本没有
    //   image_picker_for_web —— 因为 web_plugin_registrant.dart 被缓存复用，
    //   还是加依赖之前那份。结果 Web 端一点「Choose from library」毫无反应。
    //   这里用两条不依赖插件版本的判据把它钉住。
    final Directory buildDir = Directory('.dart_tool/flutter_build');

    List<File> registrants() => buildDir.existsSync()
        ? buildDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((File f) => f.path.endsWith('web_plugin_registrant.dart'))
            .toList()
        : <File>[];

    test('注册文件必须不早于依赖集（过期就是那次事故的形态）', () {
      final List<File> regs = registrants();
      if (regs.isEmpty) {
        // 没构建过 Web（例如只跑移动端）时跳过 —— 不能因此判失败。
        return;
      }
      final File reg = regs.first;
      // ★ 基准是 `pubspec.lock`，**不是** `pubspec.yaml`。
      //   yaml 里还写着 assets / fonts，改资源目录也会刷新它的 mtime；
      //   拿它当基准会在「只是加了张图」时报假警报（实测踩到过）。
      //   lock 只在依赖集变化时才动，才是「需要重新生成注册表」的精确条件。
      final File lock = File('pubspec.lock');
      if (!lock.existsSync()) return;

      expect(
        reg.statSync().modified.isBefore(lock.statSync().modified),
        isFalse,
        reason: '${reg.path} 比 pubspec.lock 还旧 —— 依赖集变了但注册表没重新生成。'
            '此时新加的 Web 插件不会生效，且构建/测试全绿。'
            '修复：flutter clean && flutter pub get && flutter build web --release',
      );
    });

    test('注册文件里必须能看到 image_picker_for_web', () {
      final List<File> regs = registrants();
      if (regs.isEmpty) return;
      final String text = regs.first.readAsStringSync();
      expect(
        text.contains('image_picker_for_web'),
        isTrue,
        reason: '注册文件里没有 image_picker_for_web —— '
            'Web 端头像选择会静默失效（见本组第一条的说明）',
      );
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

/// 从一个方法签名处开始，按大括号配平截出方法体。
///
/// ## 两个必须处理好的细节（这个 helper 的第一版两个都踩了）
///
/// 1. **先剥掉注释。** 项目里大量使用 `///` 文档注释，而文档注释里会出现
///    大括号（比如 `{uid}`、`{@link}`）—— 直接 `indexOf('{')` 会命中注释里的
///    那个，截出来的「方法体」只有几十个字符。本 helper 第一版就这样，
///    结果是两条断言报「body 里没有 avatarUrl」，而源码里明明有。
///
/// 2. **带命名参数的方法，签名里就有大括号。**
///    `syncFriendsFromCloud({ bool deleteOnEmpty = false }) async {`
///    —— 第一个 `{` 是**参数表**，不是方法体。所以要先跳过整个参数表
///    （配平到与它对应的 `}`），再往后找方法体的 `{`。
String _methodBody(String source, String signature) {
  final int start = source.indexOf(signature);
  if (start < 0) return '';
  final String from = _stripComments(source.substring(start));

  // 跳过参数表：从签名里的第一个 { 开始配平，找到它的闭括号。
  int idx = from.indexOf('{');
  if (idx >= 0) {
    // 参数表紧跟在 `(` 之后才是；若 `{` 出现在 `)` 之后，那就是方法体本身。
    final int paren = from.indexOf('(');
    if (paren >= 0 && idx < paren) {
      // 异常形态，按方法体处理。
    } else if (paren >= 0) {
      final int closeParen = _matchingParen(from, paren);
      if (closeParen > 0 && idx < closeParen) {
        idx = from.indexOf('{', closeParen);
      }
    }
  }
  if (idx < 0) return '';

  int depth = 0;
  for (int i = idx; i < from.length; i++) {
    final String c = from[i];
    if (c == '{') {
      depth++;
    } else if (c == '}') {
      depth--;
      if (depth == 0) return from.substring(idx, i + 1);
    }
  }
  return from.substring(idx);
}

/// 找到与 [open] 处 `(` 配对的 `)` 下标；找不到返回 -1。
int _matchingParen(String s, int open) {
  int depth = 0;
  for (int i = open; i < s.length; i++) {
    if (s[i] == '(') {
      depth++;
    } else if (s[i] == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

/// 逐行剥掉 `//` 行注释与 `///` 文档注释。
///
/// 判据是「`//` 之前全是空白」才算行注释 —— 不判「`//` 是否在字符串里」。
/// 本项目大量使用 Markdown 反引号包裹的行内代码（`active_call_page.dart`
/// 里有 198 个反引号），任何做「引号配对」的状态机都会被奇数个反引号
/// 带偏，把真实代码当成字符串吞掉。逐行判断没有状态，也就没有这类 bug。
String _stripComments(String src) {
  final StringBuffer out = StringBuffer();
  for (final String line in src.split('\n')) {
    final int slash = line.indexOf('//');
    final bool wholeLineComment =
        slash >= 0 && line.substring(0, slash).trim().isEmpty;
    out.writeln(wholeLineComment ? '' : line);
  }
  final String joined = out.toString();
  return joined.endsWith('\n')
      ? joined.substring(0, joined.length - 1)
      : joined;
}

/// 只取 `SettingsPage` 那一段源码。
///
/// 同一个文件里还住着 `AvailabilitySettingsPage` 与
/// `NotificationSettingsPage`，对「设置首页有什么/没什么」的断言必须限定作用域，
/// 否则会拿通知页的内容去判首页。
String _settingsPageOnly(String src) {
  final int start = src.indexOf('class SettingsPage');
  if (start < 0) throw StateError('找不到 SettingsPage');
  final int next = src.indexOf('\nclass ', start + 1);
  return src.substring(start, next < 0 ? src.length : next);
}
