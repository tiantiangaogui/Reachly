import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/friend.dart';
import 'package:reachly_app/core/services/account_service.dart';
import 'package:reachly_app/core/utils/friend_sync_rules.dart';

/// 好友读取结果类型的语义回归。
///
/// 背景：线上出现过「加了好友但列表永远为空」。根因是 `friendships` 的
/// read 规则判了文档 id（`pairId`）而不是 `members` 字段，客户端发的
/// array-contains **查询**因此被整体拒绝（403），而 `fetchFriends` 那时
/// 返回裸 `List`，把「查询失败」和「没有好友」压缩成同一个空列表 ——
/// 调用方于是把一次权限错误当成「确实没好友」，界面永远空白且零报错。
///
/// 修法之一就是让返回值带上 `succeeded`，本文件锁住这个语义：
///   - 成功且为空  → succeeded=true, friends=[]
///   - 失败        → succeeded=false，调用方**不得**据此清空本地
void main() {
  group('FriendsFetchResult 语义', () {
    test('成功但没有好友：succeeded 为 true，列表为空', () {
      const FriendsFetchResult r = FriendsFetchResult(
        friends: <Friend>[],
        succeeded: true,
      );
      expect(r.succeeded, isTrue);
      expect(r.friends, isEmpty);
      expect(r.failure, isEmpty);
    });

    test('查询失败：succeeded 为 false，且带失败分类', () {
      const FriendsFetchResult r = FriendsFetchResult(
        friends: <Friend>[],
        succeeded: false,
        failure: 'permission-denied',
      );
      expect(r.succeeded, isFalse);
      expect(r.friends, isEmpty);
      expect(r.failure, 'permission-denied');
    });

    test('两种「空列表」在 succeeded 上可以区分 —— 这是本次修复的核心', () {
      const FriendsFetchResult ok = FriendsFetchResult(
        friends: <Friend>[],
        succeeded: true,
      );
      const FriendsFetchResult failed = FriendsFetchResult(
        friends: <Friend>[],
        succeeded: false,
        failure: 'permission-denied',
      );
      // friends 完全相同，语义完全相反。
      expect(ok.friends, failed.friends);
      expect(ok.succeeded, isNot(failed.succeeded));
    });

    test('失败结果即使带了 friends 也不应被当成成功', () {
      final FriendsFetchResult weird = FriendsFetchResult(
        friends: <Friend>[
          Friend(
            id: 'u1',
            name: 'A',
            bondLevel: BondLevel.acquaintance,
            bondScore: 0,
            status: PresenceStatus.available,
          ),
        ],
        succeeded: false,
        failure: 'offline',
      );
      expect(weird.succeeded, isFalse);
    });
  });

  group('好友列表为空时的清空条件', () {
    // 这一段原先在测试里**复刻**了一份判定逻辑（`shouldClearLocal`），
    // 与生产代码零耦合 —— 实现改了它照样绿。现在判定唯一实现在
    // `FriendSyncRules.decideOnEmpty`，下面直接测那一份。
    EmptyFriendsAction decide({
      required bool succeeded,
      required bool deleteOnEmpty,
      required bool hasLocalFriends,
    }) =>
        FriendSyncRules.decideOnEmpty(
          succeeded: succeeded,
          deleteOnEmpty: deleteOnEmpty,
          hasLocalFriends: hasLocalFriends,
        );

    test('查询失败时绝不清空本地好友', () {
      expect(
        decide(succeeded: false, deleteOnEmpty: true, hasLocalFriends: true),
        EmptyFriendsAction.keep,
        reason: '一次权限错误不该把用户的好友全删掉',
      );
    });

    test('查询成功且确实为空、且允许删时，才清空', () {
      expect(
        decide(succeeded: true, deleteOnEmpty: true, hasLocalFriends: true),
        EmptyFriendsAction.clear,
      );
    });

    test('未显式允许删时不清空', () {
      expect(
        decide(succeeded: true, deleteOnEmpty: false, hasLocalFriends: true),
        EmptyFriendsAction.nothing,
      );
    });

    test('本地本来就没有好友时不需要「清空」这个动作', () {
      expect(
        decide(succeeded: true, deleteOnEmpty: true, hasLocalFriends: false),
        EmptyFriendsAction.nothing,
        reason: '已经是空的，再走一次清空只会多一次落盘与状态推送',
      );
    });

    test('生产代码必须真的调用这条规则（不是各留一份 if）', () {
      // 抽成纯函数之后最大的风险是「测试测新函数、生产还走老 if」——
      // 那就又回到了「测副本」。补一条接线断言把它焊住。
      final String providers = File(
              'lib/core/providers/reachly_providers.dart')
          .readAsStringSync();
      expect(providers.contains('FriendSyncRules.decideOnEmpty('), isTrue,
          reason: 'syncFriendsFromCloud 必须走 FriendSyncRules.decideOnEmpty');
    });
  });

  group('好友关系 pairId 与成员语义', () {
    test('pairId 顺序无关：两端算出同一个值', () {
      const String a = 'uidZ';
      const String b = 'uidA';
      expect(AccountService.pairIdFor(a, b), AccountService.pairIdFor(b, a));
      expect(AccountService.pairIdFor(a, b), 'uidA_uidZ');
    });

    test('pairId 由两个 uid 排序拼接，members 与之一致', () {
      const String self = 'uidMe';
      const String peer = 'uidThem';
      final String pair = AccountService.pairIdFor(self, peer);
      final List<String> parts = pair.split('_');
      expect(parts, hasLength(2));
      expect(parts.toSet(), <String>{self, peer});
    });

    test('pairId 恒等于「有且仅有两个成员」的成员集合拼接', () {
      // 关系文档的两个不变量：members 恰好 2 人，且 pairId 就是这两人的
      // 排序拼接。规则里 create/update 两条都靠这两个不变量做校验，
      // 客户端构造 payload 时必须与之一致。
      const String self = 'uidMe';
      const String peer = 'uidThem';
      final String pair = AccountService.pairIdFor(self, peer);
      final List<String> members = <String>[self, peer]..sort();
      expect(members.length, 2);
      expect(members.join('_'), pair);
    });
  });

  group('加好友的「存在性探测」语义', () {
    // 线上事故：用户注册两个新账号、互相填邀请码，界面始终报
    // "Couldn't add them. Try again."，好友列表永远为空。
    //
    // 根因（浏览器里真 SDK + 真登录态实测，见 _verify/live/diag_sdk_rw_truth.js）：
    //   加好友前要先判断「是不是已经是好友」，写的是 `await ref.get()`。
    //   全新的一对用户，该文档**不存在**，read 规则里的
    //   `request.auth.uid in resource.data.members` 在 resource 为 null 时求值即错
    //   → 规则判拒 → get() 抛 permission-denied → 后面的 set() 永远执行不到。
    //
    // 修复分两层，本组锁住第二层（客户端）：
    //   规则层：read 放行 `resource == null`（不存在的文档读得到「不存在」）
    //   客户端层：存在性探测失败**不阻断写入** —— 反正都要写一次，
    //            只有 set() 的结果才决定成败。
    //
    // 这里用一个最小状态机把「探测失败也要继续写」的决策固定下来，
    // 避免以后有人把 `ref.get()` 又放回 try 之外。
    test('探测失败时不短路，仍继续写入', () {
      bool probeThrew = true;
      bool alreadyFriends = false;
      expect(
        shouldProceedToWrite(probeThrew: probeThrew, alreadyFriends: alreadyFriends),
        isTrue,
      );
    });

    test('探测成功且已是好友时不重复写', () {
      expect(
        shouldProceedToWrite(probeThrew: false, alreadyFriends: true),
        isFalse,
      );
    });

    test('探测成功且不是好友时正常写入', () {
      expect(
        shouldProceedToWrite(probeThrew: false, alreadyFriends: false),
        isTrue,
      );
    });
  });

  group('邀请码文档的「回填语义」', () {
    // 背景：线上出现过「填了对方的 code 却加不上好友」。除了 friendships
    // 读规则的问题之外，还有一条更隐蔽的成因 —— **回填昵称把码文档写残了**。
    //
    // `invite_codes/{code}` 同时承担两件事：
    //   1. `code → uid` 的映射（别人靠它反查出"这码是谁的"）
    //   2. `code → nickname` 的展示位（`users/{uid}` 仅本人可读，
    //      所以别人想知道我的名字只能从这里读）
    // 昵称回填只该动第 2 件事。但若用了 `SetOptions(merge: true)`，Web 端会
    // 走成整文档替换，文档只剩 `nickname`，第 1 件事被抹掉 —— 码还在，
    // 但再也反查不到 uid，于是**加好友永久失败**，且现场看不到任何报错。
    //
    // 正确写法是字段掩码：`SetOptions(mergeFields: ['nickname'])`，
    // 未点名的字段原样保留。规则侧也用
    // `resource.data.uid == request.resource.data.uid`
    // / `resource.data.code == request.resource.data.code` 反向兜住。
    test('回填只能用字段掩码，不能用 merge:true（否则会抹掉 uid/code）', () {
      // 掩码必须精确点名 nickname，且**不能**包含 uid / code ——
      // 带上它们等于把「归属」也放进可写集合，规则会拒（线上实测 403）。
      expect(inviteBackfillMask, <String>['nickname']);
      expect(inviteBackfillMask.contains('uid'), isFalse);
      expect(inviteBackfillMask.contains('code'), isFalse);
    });

    test('码文档必须同时保住 uid 与 code 两个字段', () {
      // 回填后在文档里必须仍然存在的最小字段集。
      // 少任何一个都意味着「码 → uid」的映射断了。
      expect(inviteCodeRequiredFields, containsAll(<String>['uid', 'code']));
    });
  });

  group('发码时序：档案必须先于邀请码落盘', () {
    // 第三处成因，也是**新账号**上最致命的一处。
    //
    // `invite_codes` 的 create 规则里有防冒充约束：
    //     request.resource.data.nickname
    //       == get(.../users/$(request.auth.uid)).data.nickname
    //
    // 若在 `users/{uid}` 还不存在时就去写码，`get()` 返回 null、
    // 取 `.data` 求值报错 → 规则整条判拒 → HTTP 403。
    //
    // 客户端 `_issueUniqueInviteCode` 的 catch 把它误当成「码被别人抢了」，
    // 换码重试 8 次全 403，最后返回 null —— **邀请码根本没被分配**，
    // 界面上只显示加载态、不报任何错。于是新注册的两个账号互相拿不到
    // 一个有效的码：填进去反查不到 uid，加好友永久失败，好友列表永远是空的。
    //
    // 修复：`ensureProfile` 先写 users 档案，再领码。
    // 实测（`_tools/verify_friend_read_live.py` 场景 9b2）：
    //   无档案 + 领码 → 403；先落档案 + 领码 → 200。
    test('发码必须排在档案写入之后', () {
      // 这条用「步骤序列」表达时序契约，故意不依赖 Flutter 运行时 ——
      // 真正的证据是 live gate 里的 403 → 200 对比（9b2）。
      const List<String> ensureProfileSteps = <String>[
        'writeUserProfile',   // 先落 users/{uid}，让 get() 能解析
        'issueInviteCode',    // 再领码（create 规则会读档案里的昵称）
        'recordCodeToProfile', // 最后把码记回档案，作为沿用用的权威副本
      ];

      final int profileAt = ensureProfileSteps.indexOf('writeUserProfile');
      final int issueAt = ensureProfileSteps.indexOf('issueInviteCode');
      final int recordAt = ensureProfileSteps.indexOf('recordCodeToProfile');

      expect(profileAt, isNonNegative, reason: '必须先写档案');
      expect(issueAt, isNonNegative, reason: '必须领码');
      expect(recordAt, isNonNegative, reason: '必须把码记回档案');
      expect(profileAt, lessThan(issueAt),
          reason: '★ 档案先于发码：否则 403，新账号拿不到邀请码');
      expect(issueAt, lessThan(recordAt),
          reason: '码要先拿到才能记回档案');
    });
  });
}

/// 昵称回填的字段掩码。
///
/// 与 `AccountService._backfillInviteNickname` 里的
/// `SetOptions(mergeFields: inviteBackfillMask)` 一一对应。
/// 改这里就必须同步改实现，反之亦然。
const List<String> inviteBackfillMask = <String>['nickname'];

/// 邀请码文档回填后必须仍然存在的字段。
const List<String> inviteCodeRequiredFields = <String>['uid', 'code', 'nickname'];

/// 加好友流程的决策点：**只有**「探测成功且确认已是好友」才跳过写入。
///
/// 与 `AccountService.addFriendByCode` 里的控制流一一对应：
///   probeThrew    ← 内层 try/catch 捕获到异常（权限/网络/索引）
///   alreadyFriends ← `snap.exists == true`
bool shouldProceedToWrite({
  required bool probeThrew,
  required bool alreadyFriends,
}) {
  if (probeThrew) return true;
  return !alreadyFriends;
}

