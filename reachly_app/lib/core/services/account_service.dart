import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';
import '../models/active_slots.dart';
import '../models/friend.dart';
import '../models/user.dart';

/// 云端账号档案 + 邀请码 + 双向好友关系。
///
/// ## 为什么需要 `users/{uid}` 之外的一个索引集合
///
/// 规则里 `apps/reachly/users/{uid}` 是**仅本人可读**的。这是对的（档案里有
/// email），但它导致一个硬约束：**客户端无法用「别人的邀请码」查到「别人的 uid」**。
/// 所以必须有 `invite_codes/{code}` 这个**只暴露 code → uid 映射**的轻量索引。
///
/// 索引里刻意只放 uid 和昵称，**不放 email** —— 邀请码要能公开分享
/// （截图、发消息），索引集合因此不能承载任何敏感字段。
///
/// ## 双向关系为什么两端各写一次
///
/// `friendships/{pairId}` 是**一个共享文档**（两端读同一个 pairId），
/// 但规则要求写入者必须是 pairId 里的一方。两端各自写自己的那一份就够：
/// 文档是同一个，后写的 merge 上去，两端读到的都是最终状态。
///
/// `pairId` 由两个 uid **排序后**拼接 —— 不排序的话 A 算出 `A_B`、B 算出
/// `B_A`，两端各写一个文档、各读一个文档，表现是「我加了他，但我这边没有他」。
class AccountService {
  AccountService._();

  static String get _ns => Env.appNamespace;

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _profiles =>
      _db.collection('apps/$_ns/users');

  static CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection('apps/$_ns/invite_codes');

  static CollectionReference<Map<String, dynamic>> get _friendships =>
      _db.collection('apps/$_ns/friendships');

  /// 邀请码字符集：**排除易混字符 0/O/1/I**，避免用户手抄出错。
  static const String inviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const int inviteLength = 6;

  /// 昵称回填的字段掩码：**只允许改动 nickname 这一个字段**。
  ///
  /// ⚠️ 这里必须是 `mergeFields`（真正的字段掩码），不能用 `merge: true`。
  /// `merge: true` 在 Web 端会退化成整文档替换，把 `uid`/`code` 一起抹掉 ——
  /// 码还在、但「码 → uid」的映射断了，别人拿这个码加好友会**永久失败**，
  /// 且现场没有任何报错。`test/friends_sync_semantics_test.dart` 锁住这条。
  static const List<String> inviteBackfillMask = <String>['nickname'];

  /// 改头像时的字段掩码：**只允许改动 avatarUrl 这一个字段**。
  ///
  /// 理由与 [inviteBackfillMask] 完全相同 —— 见上面那段。
  /// 直接把这两个掩码分开命名而不是共用一个常量：它们约束的是**不同的
  /// 调用场景**，将来若某个场景需要一起改两个字段，改错一个常量就会
  /// 悄悄放宽另一个场景。
  static const List<String> avatarMask = <String>['avatarUrl'];

  // ── 档案 ────────────────────────────────────────────────

  /// 当前登录的 uid —— **Firebase Auth 的**，不是本地缓存的那份。
  ///
  /// 两者会不一致，而且不一致的时机很常见：`FirebaseAuth.currentUser`
  /// 在登录完成那一刻就有值，而本地 `user_id` 是随后几步才写入的。
  /// 此时若拿本地那份做判断，会得出「没有 uid」的错误结论。
  ///
  /// 注意云端连接是在 `completeSignIn` 里**登录之后**才建立的
  /// （`FirestoreSync.connect` 只认已登录的账号），所以这里读到 uid
  /// 就意味着云端可用。
  ///
  /// 对外暴露它是为了让「云端文档路径」与「上传资源的 public_id 前缀」
  /// 用**同一个来源**——两者不一致会导致头像文件归属不到正确的用户。
  static String get currentUid =>
      FirebaseAuth.instance.currentUser?.uid ?? '';

  /// 把对外 ID 与性别写进自己的档案。
  ///
  /// 只 merge 这两个字段：`users/{uid}` 里还有昵称、邀请码、条款同意时间，
  /// 整文档覆盖会把它们抹掉（这个坑在 `updateAvatarUrl` 上踩过）。
  ///
  /// 失败不抛：ID 已经在本地生效，下次登录 `ensureProfile` 会带着本地这份
  /// 再写一次，属于「晚到但会到」。
  static Future<void> savePublicIdentity({
    required String gender,
    required String publicId,
  }) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await _profiles.doc(uid).set(
        <String, dynamic>{
          'gender': gender,
          'publicId': publicId,
          'publicIdIssuedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } on Object catch (e) {
      debugPrint('写入对外 ID 失败：$e');
    }
  }

  /// 读取自己的云端档案；不存在返回 null。
  static Future<UserProfile?> fetchMyProfile() async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _profiles.doc(uid).get();
      final Map<String, dynamic>? data = snap.data();
      if (data == null) return null;
      return _profileFrom(uid, data);
    } on Object catch (e) {
      debugPrint('读取云端档案失败：$e');
      return null;
    }
  }

  /// 确保云端档案存在，并在缺少邀请码时补发一个。
  ///
  /// 幂等：已存在的 inviteCode 一律沿用，不会因为多登录一次就换码
  /// （换码会让已经发出去的码失效，对方兑换时报「找不到」）。
  static Future<UserProfile?> ensureProfile({
    required String displayName,
    String email = '',
    String termsVersion = '',
  }) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    final DocumentReference<Map<String, dynamic>> ref = _profiles.doc(uid);

    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
      final Map<String, dynamic>? existing = snap.data();

      final String nickname = displayName.trim().isEmpty
          ? (existing?['nickname'] as String? ?? 'Friend')
          : displayName.trim();

      // ── 顺序在这里是**语义正确性**，不是风格问题 ────────────────
      //
      // 必须先落 `users/{uid}` 档案，**再**去领邀请码。反过来会踩一个
      // 完全静默的坑（实测复现，见 `_tools/diag_invite_create_403.py`）：
      //
      //   `invite_codes` 的 create 规则里有一条防冒充约束：
      //       request.resource.data.nickname
      //         == get(.../users/$(request.auth.uid)).data.nickname
      //   新账号此时 `users/{uid}` **还不存在** → `get()` 返回 null →
      //   取 `.data.nickname` 求值报错 → 整条规则判拒 → HTTP 403。
      //
      //   实测矩阵（同一账号、只改一个变量）：
      //     无 users 文档 + 带 nickname  → 403   ← 就是这个组合
      //     无 users 文档 + 不带 nickname → 200
      //     users 文档存在 + 昵称一致     → 200
      //     users 文档存在 + 昵称冒充     → 403（防冒充按预期生效）
      //
      // 后果非常隐蔽：`_issueUniqueInviteCode` 的 catch 把它当成「码被抢了」
      // 而换码重试，连试 8 次全是 403，最后返回 null —— **邀请码根本没被分配**。
      // 界面只显示加载态；对方拿到/输入这个码时反查不到 uid，
      // 于是「填了码但加不上好友、好友列表永远是空的」。
      //
      // 所以：档案先写，码后领。顺带的好处是 `_nicknameOf` 之外，
      // 服务端规则也能立刻通过 `get()` 看到权威昵称。
      final Map<String, dynamic> baseProfile = <String, dynamic>{
        'uid': uid,
        'nickname': nickname,
        'updatedAt': FieldValue.serverTimestamp(),
        if (email.isNotEmpty) 'email': email,
        // createdAt 只写一次 —— 用 merge + 判断存在性，而不是无条件覆盖。
        if (existing == null) 'createdAt': FieldValue.serverTimestamp(),
        // ── 法律条款同意 ────────────────────────────────────
        //
        // 条件写、不无条件写：`termsAcceptedAt` 要回答的是「他**第一次**
        // 同意这一版是什么时候」。无条件写会把它刷成最近一次登录的时间，
        // 那份记录就没有证据价值了。
        //
        // 放在这里而不是单开一个方法，是为了省掉一次额外的读 ——
        // 上面那次 `ref.get()` 已经拿到了 existing，够判断了。
        if (termsVersion.isNotEmpty &&
            existing?['termsVersion'] != termsVersion) ...<String, dynamic>{
          'termsVersion': termsVersion,
          'termsAcceptedAt': FieldValue.serverTimestamp(),
        },
      };
      await ref.set(baseProfile, SetOptions(merge: true));

      // 已存在的邀请码一律沿用：换码会让已经发出去的码失效，
      // 对方兑换时报「找不到」，而用户完全不知道发生了什么。
      final String? existingCode = existing?['inviteCode'] as String?;
      final String? issued =
          existingCode ?? await _issueUniqueInviteCode(uid: uid);
      if (issued == null) {
        // 索引仍写不进去（网络问题 / 码空间异常）：档案已经落好了，
        // 只是没有邀请码。UI 会显示加载态而不是一个假码，
        // 下次进「添加好友」页会重新尝试领取。
        return UserProfile(
          id: uid,
          displayName: nickname,
          email: (existing?['email'] as String?) ?? email,
        );
      }

      // 昵称回填：码文档里缺 nickname（早期版本写的）或与当前昵称不一致时补上。
      // 这一步是「别人能正确显示我的名字」的前提 —— 见 [_lookupInvite]。
      // 失败不影响主流程（码本身仍然可用），所以不抛。
      await _backfillInviteNickname(code: issued, nickname: nickname);

      // 把码记回档案，作为**权威副本**。这样下次登录能沿用同一个码，
      // 而不是每次重新分配一个（旧码会立刻失效，对方兑换报「找不到」）。
      await ref.set(<String, dynamic>{
        'inviteCode': issued,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return UserProfile(
        id: uid,
        displayName: nickname,
        email: (existing?['email'] as String?) ?? email,
        inviteCode: issued,
      );
    } on Object catch (e) {
      debugPrint('写入云端档案失败：$e');
      return null;
    }
  }

  /// 改昵称。邀请码不变，好友列表里显示的名字两端同步更新。
  static Future<bool> updateNickname(String nickname) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    final String trimmed = nickname.trim();
    if (uid == null || trimmed.isEmpty) return false;
    try {
      await _profiles.doc(uid).set(<String, dynamic>{
        'uid': uid,
        'nickname': trimmed,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } on Object catch (e) {
      debugPrint('更新昵称失败：$e');
      return false;
    }
  }

  /// 记录用户接受的法律文本版本。
  ///
  /// 走这条路而不是并入 [ensureProfile] 的场合只有一个：用户**已登录**时
  /// 条款升版、需要重新同意 —— 那时不会再有一次登录，`ensureProfile`
  /// 也就不会跑到。
  ///
  /// ⚠️ 先读后写，且只在云端版本不同时才写。理由是 `termsAcceptedAt` 的
  /// 语义为「第一次同意**这一版**的时间」；无条件覆盖会把它刷成最近一次
  /// 调用的时间，那份记录就不再能回答「他什么时候同意的」。
  ///
  /// 失败只留痕、不抛：写一份同意记录失败，不该让用户正在做的事失败。
  static Future<bool> recordConsent({required String version}) async {
    if (version.isEmpty) return false;
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    try {
      final DocumentReference<Map<String, dynamic>> ref = _profiles.doc(uid);
      final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
      if (snap.data()?['termsVersion'] == version) return true;

      await ref.set(<String, dynamic>{
        'termsVersion': version,
        'termsAcceptedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } on Object catch (e) {
      debugPrint('写入条款同意记录失败（不影响使用）：$e');
      return false;
    }
  }

  /// 写我的头像地址（权威副本，只有本人读得到）。
  ///
  /// 传空串表示**清掉头像**，界面回退到占位人像。
  ///
  /// ⚠️ 这里用的还是 `merge: true` + 显式带 `uid`，与 [updateNickname] 一致。
  /// 之所以**不能**改成只有 `{avatarUrl}` 的 `merge: true` —— Web 端
  /// `merge: true` 会退化成整文档替换，把 `nickname`/`inviteCode` 一起抹掉，
  /// 用户改个头像回来发现邀请码没了。要么带上全部要保留的字段，
  /// 要么走 `mergeFields`，本方法选了前者（字段少，写起来更直观）。
  static Future<bool> updateAvatarUrl(String url) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    try {
      await _profiles.doc(uid).set(<String, dynamic>{
        'uid': uid,
        'avatarUrl': url.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      return true;
    } on Object catch (e) {
      debugPrint('更新头像失败：$e');
      return false;
    }
  }

  /// 把我的头像同步到**所有好友的关系文档**上。
  ///
  /// ## 为什么必须冗余一份
  ///
  /// `users/{uid}` 是**仅本人可读**的（里面有 email）。好友要显示我的头像，
  /// 只能从我俩共享的那个文档读 —— 也就是 `friendships/{pairId}`。
  /// 这和 `names` 里冗余昵称是同一个理由、同一处位置。
  ///
  /// ## 为什么是逐个文档写而不是一次批量
  ///
  /// 关系文档的 update 规则要求 `request.auth.uid in resource.data.members`，
  /// 用 `WriteBatch` 提交多条也满足 —— 但每条都要能通过规则，而 `batch.commit()`
  /// 是**全有或全无**：将来某一条关系文档被规则拒（比如对端删号改了 members），
  /// 整批都会失败，我的头像就一个都同步不出去。逐个写能让失败局部化：
  /// 同步 10 个好友，其中 1 个失败，另外 9 个照样更新。
  ///
  /// 返回成功同步的文档数，供调用方判断是否需要提示。
  static Future<int> propagateAvatarToFriends(String url) async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return 0;
    final String trimmed = url.trim();
    try {
      final QuerySnapshot<Map<String, dynamic>> rels = await _friendships
          .where('members', arrayContains: self)
          .get();
      int ok = 0;
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in rels.docs) {
        try {
          await d.reference.set(<String, dynamic>{
            'avatars': <String, dynamic>{self: trimmed},
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          ok++;
        } on Object catch (e) {
          debugPrint('同步头像到好友关系失败（${d.id}）：$e');
        }
      }
      return ok;
    } on Object catch (e) {
      debugPrint('同步头像失败：$e');
      return 0;
    }
  }

  // ── 活跃档位 ────────────────────────────────────────────

  /// 把我声明的活跃档位同步给所有好友。
  ///
  /// 与 [propagateAvatarToFriends] 同一个位置、同一个理由：
  /// `users/{uid}` 仅本人可读，好友要看到「我通常什么时候在」，
  /// 只能从我俩共享的 `friendships/{pairId}` 读。字段名 `availability`，
  /// 值的形状与 `names` / `avatars` 一致：`{我的 uid: "evenings,weekends"}`。
  ///
  /// 同样逐个文档写、不让一条失败拖垮全部（理由见
  /// [propagateAvatarToFriends] 的注释）。
  ///
  /// 传空串是合法操作，语义是「我不公开活跃时间」—— 好友那边会退回
  /// 「上次通话」这个他本端观测到的事实，不会显示成「随时可打」。
  ///
  /// 但**空串会写成空值而不是把键删掉**：两端各写自己那一格，
  /// 删键需要先读文档再决定，多一次往返且可能与对方的写入打架。
  /// 写空值语义等价，且天然是幂等的。
  static Future<int> propagateAvailabilityToFriends(List<String> slots) async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return 0;
    final String encoded = ActiveSlots.encode(slots);
    try {
      final QuerySnapshot<Map<String, dynamic>> rels = await _friendships
          .where('members', arrayContains: self)
          .get();
      int ok = 0;
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in rels.docs) {
        try {
          await d.reference.set(<String, dynamic>{
            'availability': <String, dynamic>{self: encoded},
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          ok++;
        } on Object catch (e) {
          debugPrint('同步活跃档位到好友关系失败（${d.id}）：$e');
        }
      }
      return ok;
    } on Object catch (e) {
      debugPrint('同步活跃档位失败：$e');
      return 0;
    }
  }

  // ── 邀请码 ──────────────────────────────────────────────

  /// 生成一个未被占用的邀请码，并写入索引。
  ///
  /// 冲突重试上限 8 次：字符集 32^6 ≈ 10.7 亿，实际注册量下冲突概率极低；
  /// 连续 8 次都撞说明索引被占满或规则有问题，此时放弃而不是死循环。
  static Future<String?> _issueUniqueInviteCode({required String uid}) async {
    final String nickname = _nicknameOf(FirebaseAuth.instance.currentUser);
    for (int attempt = 0; attempt < 8; attempt++) {
      final String code = generateInviteCode();
      final DocumentReference<Map<String, dynamic>> ref = _invites.doc(code);
      final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
      if (snap.exists) {
        // 已占用：可能正好是自己刚写过的（例如上次写到一半失败），
        // 这种情况直接认领，不换新码。
        if (snap.data()?['uid'] == uid) return code;
        continue;
      }
      try {
        await ref.set(<String, dynamic>{
          'code': code,
          'uid': uid,
          // 昵称冗余一份到这里。
          //
          // 为什么必须冗余：`users/{uid}` 是**仅本人可读**（规则按 uid 归属），
          // 所以 A 想显示 B 的名字时**读不到** B 的档案 —— `_peerNickname`
          // 会 403、被 catch 吞掉、回退成 'Friend'，好友列表里于是全是
          // 一排「Friend」，用户以为没加上。
          //
          // `invite_codes/{code}` 是登录即可读的（客户端唯一能跨用户读到
          // 昵称的地方），所以把昵称放这里。它的权威副本仍在 `users/{uid}`。
          //
          // ⚠️ 规则要求 create 时 `nickname` 必须与请求者自己的档案一致 ——
          // 见 `_tools/reachly_rules_block.txt` 里 invite_codes 那段的注释：
          // 不允许把别人的名字写进我的码里。
          'nickname': nickname,
          'createdAt': FieldValue.serverTimestamp(),
        });
        return code;
      } on Object catch (e) {
        // 到这一步可能是：
        //   a) 「先读后写」之间被别人抢走了这个码 → 规则的 create 因文档已存在而拒；
        //   b) **`users/{uid}` 还没落盘** → create 里的 `get()` 求值失败 → 403
        //      （调用方 `ensureProfile` 已经改成「先写档案再领码」来规避；
        //       这里保留重试作为兜底，避免任何残留时序问题把发码流程判死）；
        //   c) 网络抖动。
        // 三种都该换一个码重试，而不是把整个发码流程判死 —— 之前这里没有
        // try/catch，一次 403 会让函数抛出去，用户拿不到邀请码。
        // ⚠️ 不要用 `SetOptions(merge: true)` 绕过去：那会退化成 update 语义，
        //    规则的 update 只放行「回填 nickname 且必须是自己档案里的昵称」，
        //    结果仍然是 403，只是错得更隐蔽。
        debugPrint('邀请码写入未成功，换码重试：$e');
      }
    }
    debugPrint('邀请码连续 8 次冲突，放弃生成');
    return null;
  }

  /// 把昵称回填进已有的邀请码文档。
  ///
  /// 为什么需要：`invite_codes/{code}` 是「别人加我时能看到我的名字」的
  /// 唯一来源（`users/{uid}` 仅本人可读）。早期版本写码时没带 `nickname`，
  /// 那些存量用户的码文档里没名字，别人加好友时只能显示 'Friend'。
  ///
  /// ⚠️⚠️ 必须用 `mergeFields: ['nickname']`，**不能**用 `merge: true`。
  /// 两者的差别在本项目里是致命的：
  ///
  ///   `merge: true`        等价于 REST 的字段掩码更新里「掩码 ＝ 请求体字段」，
  ///                        在 Web 端会走成 **整文档替换**：文档里只剩 nickname，
  ///                        `uid` 与 `code` 被抹掉。码还在，但「码 → uid」的
  ///                        映射没了 —— 别人拿这个码来加好友永远查不到人。
  ///                        这就是「填了对方的 code 却加不上」的成因。
  ///   `mergeFields:[...]`  才是真正的字段掩码，未被点名的字段原样保留。
  ///
  /// 规则侧对应 `reachly_rules_block.txt` 里 invite_codes update 那段：
  /// 它用 `resource.data.uid == request.resource.data.uid`
  /// / `resource.data.code == request.resource.data.code` 断言「归属没被改动」，
  /// 所以这里只要保住这两个字段就一定能通过；反过来若被抹掉，规则也会拒。
  ///
  /// 失败静默：码本身仍然可用，不影响加好友。
  static Future<void> _backfillInviteNickname({
    required String code,
    required String nickname,
  }) async {
    final String trimmed = nickname.trim();
    if (trimmed.isEmpty) return;
    try {
      await _invites.doc(code).set(<String, dynamic>{
        'nickname': trimmed,
      }, SetOptions(mergeFields: inviteBackfillMask));
    } on Object catch (e) {
      debugPrint('回填邀请码昵称失败（不影响加好友）：$e');
    }
  }

  /// 纯字符串生成，不含 IO —— 便于单测。
  static String generateInviteCode([Random? rng]) {
    final Random random = rng ?? Random.secure();
    return List<String>.generate(
      inviteLength,
      (_) => inviteAlphabet[random.nextInt(inviteAlphabet.length)],
    ).join();
  }

  /// 用邀请码查出对方 uid。
  ///
  /// 返回 null 表示码不存在。注意：**查不到和查不到是两回事** ——
  /// 码不存在、码属于自己、对端档案缺失，三者在 UI 上文案不同。
  static Future<String?> resolveInviteCode(String code) async {
    final _InviteEntry? entry = await _lookupInvite(code);
    return entry?.uid;
  }

  /// 邀请码索引的一条记录：uid + 昵称。
  ///
  /// 昵称是从这里读的，不是从 `users/{uid}` —— 后者仅本人可读。
  /// 见 `_issueUniqueInviteCode` 里关于昵称冗余的说明。
  static Future<_InviteEntry?> _lookupInvite(String code) async {
    final String normalized = code.trim().toUpperCase();
    if (normalized.length != inviteLength) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _invites.doc(normalized).get();
      final String? uid = snap.data()?['uid'] as String?;
      if (uid == null || uid.isEmpty) return null;
      final String? nick = snap.data()?['nickname'] as String?;
      return _InviteEntry(uid: uid, nickname: nick);
    } on Object catch (e) {
      debugPrint('解析邀请码失败：$e');
      return null;
    }
  }

  // ── 双向好友关系 ─────────────────────────────────────────

  /// 两个 uid 拼成稳定的 pairId（**排序后拼接**）。
  ///
  /// 排序是关键：不排序的话 A 得到 `A_B`、B 得到 `B_A`，两端各写各的，
  /// 关系永远建不起来且没有任何报错。
  static String pairIdFor(String a, String b) {
    final List<String> pair = <String>[a, b]..sort();
    return '${pair[0]}_${pair[1]}';
  }

  /// 用邀请码添加好友。返回结果枚举，让 UI 能给出准确文案。
  static Future<AddFriendResult> addFriendByCode(String rawCode) async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return AddFriendResult.notSignedIn;

    final String code = rawCode.trim().toUpperCase();
    if (code.length != inviteLength) return AddFriendResult.badCode;

    final _InviteEntry? entry = await _lookupInvite(code);
    if (entry == null) return AddFriendResult.codeNotFound;
    final String peer = entry.uid;
    if (peer == self) return AddFriendResult.selfCode;

    final String pairId = pairIdFor(self, peer);

    try {
      final DocumentReference<Map<String, dynamic>> ref =
          _friendships.doc(pairId);

      // 存在性探测：判断「是不是已经是好友」。
      //
      // 这次读**允许失败**。规则里 `allow read` 要求
      // `resource == null || 我在 members 里`，正常情况下不存在的文档
      // 会干净地返回 exists=false。但真实环境里这一步还可能因为
      // 索引未就绪、token 刚刷新、临时网络抖动而抛错 —— 那些情况下
      // 「反正都要写一次」的语义仍然成立，不该让用户看到失败。
      // 唯一真正重要的是下面的 `set()` 能不能落地。
      bool already = false;
      try {
        final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
        already = snap.exists;
      } on Object catch (e) {
        debugPrint('好友关系存在性探测失败（继续尝试写入）：$e');
      }
      if (already) {
        // 已是好友：不报错、不重建，直接算成功。用户重复点「添加」
        // 是常见行为，弹错误只会让人困惑。
        return AddFriendResult.alreadyFriends;
      }

      // 昵称冗余进关系文档：这是双方唯一都能读到对方昵称的地方
      // （`users/{uid}` 只有本人可读）。
      final String myName = _nicknameOf(FirebaseAuth.instance.currentUser);
      // 优先用邀请码索引里冗余的昵称（登录即可读）；只有它缺失时才退回
      // 去读 `users/{uid}` —— 那条路径对**别人**恒 403，等于没有。
      final String peerName = (entry.nickname?.trim().isNotEmpty ?? false)
          ? entry.nickname!.trim()
          : (await _peerNickname(peer) ?? 'Friend');

      await ref.set(<String, dynamic>{
        'pairId': pairId,
        'members': <String>[self, peer],
        '//': 'uidA_uidB，排序后拼接，两端一致',
        'names': <String, String>{self: myName, peer: peerName},
        // 头像同样冗余一份：这是双方唯一都能读到对方头像的地方。
        // 我的那份从本地档案取（权威副本在 users/{uid}，只有我自己读得到）；
        // 对方的那份此时**拿不到** —— invite_codes 只冗余昵称、不冗余头像，
        // 所以留空，等对方下次换头像或登录时由
        // [propagateAvatarToFriends] 补上。
        // 不在这里去读 `users/{peer}`：那条规则对别人恒 403，
        // 除了拖慢一次网络往返什么也得不到。
        'avatars': <String, String>{
          self: await _myAvatarUrl(),
          peer: '',
        },
        'createdBy': self,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return AddFriendResult.added;
    } on Object catch (e) {
      debugPrint('建立好友关系失败：$e');
      return AddFriendResult.failed;
    }
  }

  /// 拉取自己的全部好友关系，转成 [Friend] 列表。
  ///
  /// 查询用 `members array-contains <uid>`。
  ///
  /// ⚠️ **规则里 `friendships` 的 read 必须判 `members` 字段，不能判文档 id。**
  /// 这里发起的是**查询**而不是按 id 取文档，而 Firestore 对查询的要求是
  /// 「仅凭查询条件就能证明规则恒成立」（rules are not filters）。
  /// 查询条件里只有 members，推不出 pairId 的任何一段，所以判 pairId 的规则
  /// 会让整条查询返回 `403 PERMISSION_DENIED`（**不是**空集）。
  /// 一旦如此，[fetchSucceeded] 会是 false，[friends] 为空 —— 界面表现
  /// 就是「加了好友但列表永远是空的」。规则原文与实测证据见
  /// `_tools/reachly_rules_block.txt` 与 `_tools/verify_friend_read_live.py`。
  ///
  /// 返回值用 [FriendsFetchResult] 而不是裸 `List`：**查询失败**与
  /// **查询成功但没有好友**在语义上完全相反，调用方（`syncFriendsFromCloud`
  /// 的 `deleteOnEmpty`）必须能区分，否则一次权限错误就会把本地好友全清掉。
  static Future<FriendsFetchResult> fetchFriends() async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) {
      return const FriendsFetchResult(
        friends: <Friend>[],
        succeeded: false,
        failure: 'not-signed-in',
      );
    }

    try {
      final QuerySnapshot<Map<String, dynamic>> snap = await _friendships
          .where('members', arrayContains: self)
          .get();

      final List<Friend> out = <Friend>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
        final Map<String, dynamic> data = doc.data();
        final List<String> members =
            (data['members'] as List<dynamic>? ?? const <dynamic>[])
                .cast<String>();
        final String? peer =
            members.where((String m) => m != self).firstOrNull;
        if (peer == null) continue;

        final Map<String, dynamic> names =
            (data['names'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
        final String? peerName = (names[peer] as String?)?.trim();

        // 头像走的也是冗余副本：`users/{uid}` 仅本人可读，好友拿不到。
        // 与 names 同一个文档、同一套「两端各写自己那一份」的约定。
        final Map<String, dynamic> avatars =
            (data['avatars'] as Map<String, dynamic>?) ??
                const <String, dynamic>{};
        final String? peerAvatar = (avatars[peer] as String?)?.trim();

        // 活跃档位同样走冗余副本：对方在设置里勾选后写进这个文档，
        // 我在这里读出来。没有它，好友列表那一行只能显示写死的常量。
        final Map<String, dynamic> availability =
            (data['availability'] as Map<String, dynamic>?) ??
                const <String, dynamic>{};
        final String peerSlots = (availability[peer] as String?)?.trim() ?? '';

        out.add(Friend(
          id: peer,
          name: (peerName == null || peerName.isEmpty) ? 'Friend' : peerName,
          // 关系刚建立时是 acquaintance；后续按真实通话次数升级。
          bondLevel: BondLevel.acquaintance,
          bondScore: 0,
          // 无实时在线状态（需要 presence 通道），默认 available 让
          // 对方可被拨打 —— 这是 MVP 的取舍：宁可允许拨一个不在线的人，
          // 也不要让新加的好友显示成「离线」而根本点不动。
          status: PresenceStatus.available,
          avatarUrl: peerAvatar ?? '',
          tags: const <String>[],
          isFamily: false,
          activeSlots: ActiveSlots.parse(peerSlots),
        ));
      }
      out.sort((Friend a, Friend b) => a.name.compareTo(b.name));
      return FriendsFetchResult(friends: out, succeeded: true);
    } on Object catch (e) {
      // 不把原始异常给用户看，但**必须让调用方知道这次是失败**。
      // 早期实现直接 `return const []`，把「没权限」伪装成「没好友」，
      // 是「好友列表永远为空」能藏这么久的原因之一。
      debugPrint('拉取好友关系失败：$e');
      return FriendsFetchResult(
        friends: const <Friend>[],
        succeeded: false,
        failure: _friendlyFailure(e),
      );
    }
  }

  /// 把底层异常归类成一句可展示的原因（不含堆栈、不含原始错误串）。
  static String _friendlyFailure(Object e) {
    final String raw = e.toString();
    if (raw.contains('permission-denied') || raw.contains('PERMISSION_DENIED')) {
      return 'permission-denied';
    }
    if (raw.contains('unavailable') || raw.contains('network')) {
      return 'offline';
    }
    return 'unknown';
  }

  /// 删掉一段好友关系（双方列表同时消失）。
  static Future<bool> removeFriend(String peerUid) async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return false;
    try {
      await _friendships.doc(pairIdFor(self, peerUid)).delete();
      return true;
    } on Object catch (e) {
      debugPrint('解除好友关系失败：$e');
      return false;
    }
  }

  /// 账号删除时清掉自己参与的全部关系与索引。
  ///
  /// 只删自己那份关系文档（`pairId` 含自己才删得掉，规则也这么限）。
  static Future<void> deleteMyAccountData() async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return;
    try {
      final QuerySnapshot<Map<String, dynamic>> rels = await _friendships
          .where('members', arrayContains: self)
          .get();
      if (rels.docs.isNotEmpty) {
        final WriteBatch batch = _db.batch();
        for (final QueryDocumentSnapshot<Map<String, dynamic>> d in rels.docs) {
          // 对方还在用这个关系文档，直接删会让对方好友列表里凭空少一人。
          // 但账号删除是合规要求，且此时已无法保留自己的资料，
          // 只能把「自己」从 members/names 里摘掉，留下对方那一侧。
          final Map<String, dynamic> data = d.data();
          final List<String> remaining = (data['members'] as List<dynamic>)
              .cast<String>()
              .where((String m) => m != self)
              .toList();
          final Map<String, dynamic> names =
              Map<String, dynamic>.from(data['names'] as Map? ?? const {});
          names.remove(self);
          final Map<String, dynamic> avatars =
              Map<String, dynamic>.from(data['avatars'] as Map? ?? const {});
          avatars.remove(self);
          batch.set(
            d.reference,
            <String, dynamic>{
              'members': remaining,
              'names': names,
              'avatars': avatars,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
        await batch.commit();
      }
    } on Object catch (e) {
      debugPrint('清理好友关系失败：$e');
    }
  }

  static String _nicknameOf(User? user) {
    final String name = user?.displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final String email = user?.email ?? '';
    final int at = email.indexOf('@');
    if (at > 0) return email.substring(0, at);
    return 'Friend';
  }

  /// 我自己的头像地址（从 `users/{uid}` 读，只有本人读得到）。
  ///
  /// 建好友关系时要把它冗余进关系文档，让对端能显示我的头像。
  /// 读不到就返回空串 —— 好友看到占位人像，不影响主流程。
  ///
  /// 这里**刻意每次都读云端**而不是信本地缓存：本地缓存可能比云端旧
  /// （比如用户刚在另一台设备换过头像），而头像只是一个装饰字段，
  /// 读错一次的代价远小于把过期地址写进一个长期存在的关系文档里。
  static Future<String> _myAvatarUrl() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return '';
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _profiles.doc(user.uid).get();
      return (snap.data()?['avatarUrl'] as String?)?.trim() ?? '';
    } on Object catch (_) {
      return '';
    }
  }

  /// 取对端昵称。
  ///
  /// ⚠️ 这里读的是 `users/{uid}`，而那条规则是**仅本人可读** ——
  /// 对别人调用**必然 403**，被 catch 吞掉后返回 null。
  /// 所以它只是一个「万一规则放宽了就能用」的兜底，**不能**作为主路径：
  /// 主路径是 `invite_codes/{code}` 里冗余的 `nickname`（登录即可读），
  /// 见 [_lookupInvite] 与 `_issueUniqueInviteCode`。
  ///
  /// 教训：加好友时把对端名字一律回退成 `'Friend'`，结果是好友列表里
  /// 一排「Friend」，用户以为没加上 —— 与「列表为空」一样让人困惑。
  static Future<String?> _peerNickname(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _profiles.doc(uid).get();
      final String? name = snap.data()?['nickname'] as String?;
      return (name != null && name.isNotEmpty) ? name : null;
    } on Object catch (_) {
      return null;
    }
  }

  static UserProfile _profileFrom(String uid, Map<String, dynamic> data) {
    return UserProfile(
      id: uid,
      displayName: (data['nickname'] as String?) ?? 'Friend',
      email: (data['email'] as String?) ?? '',
      inviteCode: (data['inviteCode'] as String?) ?? '',
      avatarUrl: (data['avatarUrl'] as String?) ?? '',
    );
  }
}

/// 添加好友的结果。
enum AddFriendResult {
  added,
  alreadyFriends,
  codeNotFound,
  selfCode,
  badCode,
  notSignedIn,
  failed,
}

/// 邀请码索引里的一条记录。
///
/// 除了 uid，还带一份**冗余的昵称**：`users/{uid}` 仅本人可读，所以加好友时
/// 拿不到对端名字；而 `invite_codes/{code}` 是登录即可读的，把昵称放这里
/// 才让「显示对端叫什么」成为可能。权威副本仍在 `users/{uid}`。
class _InviteEntry {
  const _InviteEntry({required this.uid, this.nickname});

  final String uid;
  final String? nickname;
}

/// 拉取好友关系的结果。
///
/// 刻意不用裸 `List<Friend>`：**「查询成功、确实没有好友」与「查询失败」
/// 都表现为空列表**，但两者语义完全相反 —— 前者可以据此清空本地，
/// 后者绝不能。早期实现返回裸空列表，导致一次权限错误就把本地好友全清掉，
/// 且没有任何报错。现在把 [succeeded] 显式带出来。
class FriendsFetchResult {
  const FriendsFetchResult({
    required this.friends,
    required this.succeeded,
    this.failure = '',
  });

  final List<Friend> friends;

  /// true 表示查询真的成功了；false 时 [friends] 恒为空且不可作为
  /// 「没有好友」的依据。
  final bool succeeded;

  /// 失败分类：`permission-denied` / `offline` / `not-signed-in` / `unknown`。
  final String failure;
}
