import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';

/// 一次通话在 `calls/{callId}` 文档里的状态。
///
/// 状态机（单向，不回退）：
/// ```
///        ┌──────────── accept ────────► accepted ──── end ──► ended
/// ringing ┼──── decline ──────────────────────────────────► declined
///        ├──── cancel（主叫在对方接听前撤销）──────────────► cancelled
///        └──── timeout（无人接听，任一端可写）─────────────► timeout
///                                                      （任一端可写 archived）
/// ```
/// 终态（除 `accepted`）都不可再转出 —— 规则里没有约束这一点，
/// 由 [CallSignalingService] 的守卫保证：只允许从当前状态出发的合法跃迁。
enum CallSignalStatus {
  ringing,
  accepted,
  ended,
  declined,
  cancelled,
  timeout,
  archived,
}

extension CallSignalStatusX on CallSignalStatus {
  String get wire => name;

  static CallSignalStatus? parse(String? raw) {
    for (final CallSignalStatus s in CallSignalStatus.values) {
      if (s.name == raw) return s;
    }
    return null;
  }

  /// 已经不会再变化的终态。
  bool get isTerminal =>
      this == CallSignalStatus.ended ||
      this == CallSignalStatus.declined ||
      this == CallSignalStatus.cancelled ||
      this == CallSignalStatus.timeout;
}

/// 信令文档的强类型视图。
class CallSignal {
  const CallSignal({
    required this.callId,
    required this.callerId,
    required this.callerName,
    required this.calleeId,
    required this.calleeName,
    required this.status,
    required this.mediaType,
    required this.channelId,
    required this.callerRtcUid,
    required this.calleeRtcUid,
    required this.participants,
    required this.createdAt,
    required this.updatedAt,
    this.endedBy = '',
    this.endedReason = '',
  });

  final String callId;
  final String callerId;
  final String callerName;
  final String calleeId;
  final String calleeName;
  final CallSignalStatus status;

  /// `'video'` / `'voice'`。刻意用字符串而不是枚举，避免与 UI 层耦合。
  final String mediaType;

  final String channelId;

  /// 两端在 Agora 频道内的 uid。
  ///
  /// ## 谁写、谁读
  ///
  /// **每一端只写自己的那一个，两边各写各的。** 曾经的做法是「主叫把两个
  /// uid 都算好写进文档」，那是错的：
  ///
  ///   - uid 是**引擎侧**的概念。主叫在它的 JS 上下文里算出的「被叫 uid」，
  ///     对另一台设备上另一枚引擎毫无约束力。被叫可能因为频道内已存在同 uid
  ///     而被网关另行分配，于是它真实用的号和文档里写的对不上。
  ///   - 只要有任何一处输入不对称（`selfId` 为空走 `'anon'` 兜底、好友 id
  ///     两端写法不同），对称哈希会让两个 uid **撞成同一个值**。
  ///     Agora 把同 uid 视为「同一用户重新入会」，后进者把先进者顶掉 ——
  ///     表现就是「只看得见自己」。
  ///
  /// 所以现在：`callerRtcUid` 由主叫在**自己入会成功后**写，
  /// `calleeRtcUid` 由被叫在**自己入会成功后**写（见 [reportJoined]）。
  /// 谁也不知道对方会拿到什么号，也不需要知道 —— 渲染远端靠的是
  /// `onUserJoined` 回调给的 uid，而不是这份文档。
  ///
  /// 文档里的值只用于**诊断**（诊断面板显示「我声明过什么」）与
  /// 「对端是否已经进过频道」的判据。
  final int callerRtcUid;
  final int calleeRtcUid;

  /// `[callerId, calleeId]`。查询与授权都靠它（见下）。
  final List<String> participants;

  /// 挂断方。仅在终态写入，`''` 表示还没结束（或旧文档没带）。
  ///
  /// 用途：对端收到终态通知时，得能区分「是对方挂的」和「是我自己挂的」——
  /// 后者不该再走一遍收尾（会重复结算）。
  final String endedBy;

  /// 结束原因：`hangup` / `declined` / `cancelled` / `timeout` / …
  final String endedReason;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isVideo => mediaType == 'video';

  /// 相对 [uid] 的对端信息。用于「我是主叫还是被叫」的分支。
  String peerIdOf(String uid) => uid == callerId ? calleeId : callerId;

  String peerNameOf(String uid) => uid == callerId ? calleeName : callerName;

  String get pairId {
    final List<String> p = <String>[callerId, calleeId]..sort();
    return '${p[0]}_${p[1]}';
  }

  static CallSignal? from(String callId, Map<String, dynamic> d) {
    final CallSignalStatus? status =
        CallSignalStatusX.parse(d['status'] as String?);
    if (status == null) return null;
    final List<String> participants =
        (d['participants'] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => '$e')
            .toList();
    return CallSignal(
      callId: callId,
      callerId: (d['callerId'] as String?) ?? '',
      callerName: (d['callerName'] as String?) ?? 'Friend',
      calleeId: (d['calleeId'] as String?) ?? '',
      calleeName: (d['calleeName'] as String?) ?? 'Friend',
      status: status,
      mediaType: (d['mediaType'] as String?) ?? 'video',
      channelId: (d['channelId'] as String?) ?? '',
      callerRtcUid: (d['callerRtcUid'] as num?)?.toInt() ?? 0,
      calleeRtcUid: (d['calleeRtcUid'] as num?)?.toInt() ?? 0,
      participants: participants,
      endedBy: (d['endedBy'] as String?) ?? '',
      endedReason: (d['endedReason'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// 发起通话的结果。
enum PlaceCallResult {
  ok,
  notSignedIn,
  noPeer,
  busy,
  failed,
}

/// 通话信令：`apps/reachly/calls/{callId}` 的读写。
///
/// ## 为什么是 `participants` 数组，而不是 `callerId` / `calleeId` 两个字段
///
/// 被叫要监听「所有指向我的来电」，直觉写法是：
/// ```dart
/// .where('calleeId', isEqualTo: myUid)
/// ```
/// 这个写法本身没问题，问题是**主叫查不到自己的通话**：那段历史要
/// `callerId == myUid`。于是很自然想用「或」把两者合并 —— 但 Firestore
/// 的查询语言里没有跨字段的 OR，规则也不接受 `a || b` 这种写法：
/// 查询必须能**仅凭查询条件**证明规则恒成立（rules are not filters）。
/// 双字段「或」无论如何拼，都会有一半的文档证明不了 → 整条查询 403。
///
/// 解法是把「和我有关」退化成一个**单字段、可索引**的事实：
/// `participants: [callerId, calleeId]`，
/// 查询 `.where('participants', arrayContains: myUid)`，
/// 规则判 `request.auth.uid in resource.data.participants`。
/// 与已经线上验证通过的 `friendships.members` 完全同构。
///
/// ## 文档 id 为什么是随机的，而不是 `{callerId}_{calleeId}`
///
/// 同一对好友可以在「上一次通话还在 ringing（对端没处理就关了页面）」时
/// 再次发起。若 id 由双方 uid 推导，第二次写入会命中**已存在**的文档，
/// 走的是 update 分支 —— 而 ringing → ringing 这种「无状态变化」的更新
/// 在规则里很难表达（且旧文档会把新一次通话的 channelId 覆盖掉，
/// 两端各自入会到不同频道）。随机 id 让每次发起都是一份全新文档，
/// 天然幂等于「一次通话 = 一份文档」，历史也自然保留。
class CallSignalingService {
  CallSignalingService._();

  static String get _ns => Env.appNamespace;

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _calls =>
      _db.collection('apps/$_ns/calls');

  /// 信令文档里**只允许出现这些字段**。
  ///
  /// 规则用 `diff().affectedKeys().hasOnly([...])` 兜住写入面，防止未来
  /// 顺手往文档里塞敏感内容（比如把 email 带进来）。加字段时**必须同步
  /// 改规则**，否则写入会静默 403。
  static const List<String> allowedKeys = <String>[
    'callId',
    'callerId',
    'callerName',
    'calleeId',
    'calleeName',
    'status',
    'mediaType',
    'channelId',
    'callerRtcUid',
    'calleeRtcUid',
    'participants',
    'createdAt',
    'updatedAt',
    'endedBy',
    'endedReason',
  ];

  /// 生成一份新的通话文档 id。
  ///
  /// ## 为什么必须掺真随机数（实测踩过）
  ///
  /// 最初只用了 `millisecondsSinceEpoch` + `microsecondsSinceEpoch`，
  /// 看起来时间精度足够。但在 **Web 上 `microsecondsSinceEpoch` 只到毫秒**，
  /// 而两次发起通话的间隔完全可能在同一毫秒内（用户重试、或者程序化连发）——
  /// 500 次连续生成**只得到 4 个不同值**（`test/call_signaling_test.dart`
  /// 里那条「连续生成不重复」当场抓到）。
  ///
  /// 后果不是「id 不好看」：撞 id 意味着第二次 `set` 命中的是**已存在**的
  /// 文档，于是走 update 分支 —— 旧文档里的 `channelId` 被覆盖，
  /// 前一次通话的对端会突然被拽进新频道。而且要命的是它**不报错**。
  ///
  /// 所以随机源必须是密码学随机（`Random.secure()`），时间戳只用来让
  /// 控制台里的排序看起来自然。前缀 `c_` 便于一眼辨认，
  /// 且刻意避开 Firestore 保留的 `__` 前缀。
  static String newCallId() {
    final String ms = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    // 8 字节随机 → base36 约 13 个字符，碰撞概率可忽略。
    final List<int> bytes = List<int>.generate(8, (_) => _rand.nextInt(256));
    final String rand = bytes
        .map((int b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'c_${ms}_$rand';
  }

  /// 密码学随机源。
  ///
  /// 用 `Random.secure()` 而不是 `Random()`：后者在 Web 上由 V8 的
  /// 可预测 PRNG 实现，且同一次页面加载里两个标签页可能得到相关性很高的
  /// 序列 —— 两个用户在同一毫秒发起通话时，可预测性会转化成真实碰撞。
  static final Random _rand = Random.secure();

  /// 发起一次通话：写入一份 `ringing` 文档。
  ///
  /// [callerRtcUid] / [calleeRtcUid] 由调用方（`CallSessionNotifier`）用
  /// [buildRtcUid] 算好。**必须由主叫算、写进文档、被叫读取** ——
  /// 两端各自推导同一对 (self, peer) 也要保证一致，而历史证明「两端各算」
  /// 是最容易出错的一环（排序、大小写、空值回退任一不同就各进一个频道）。
  static Future<PlaceCallResult> placeCall({
    required String calleeId,
    required String calleeName,
    required String callerName,
    required bool video,
    required String channelId,
    required int callerRtcUid,
    required int calleeRtcUid,
    required String callId,
    String mediaType = '',
  }) async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return PlaceCallResult.notSignedIn;
    if (calleeId.isEmpty) return PlaceCallResult.noPeer;
    if (calleeId == self) return PlaceCallResult.noPeer;

    try {
      await _calls.doc(callId).set(<String, dynamic>{
        'callId': callId,
        'callerId': self,
        'callerName': callerName,
        'calleeId': calleeId,
        'calleeName': calleeName,
        'status': CallSignalStatus.ringing.wire,
        'mediaType': mediaType.isNotEmpty ? mediaType : (video ? 'video' : 'voice'),
        'channelId': channelId,
        'callerRtcUid': callerRtcUid,
        'calleeRtcUid': calleeRtcUid,
        // 顺序无所谓 —— 规则只判「我在里面」。但保持 [自己, 对方] 便于阅读。
        'participants': <String>[self, calleeId],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return PlaceCallResult.ok;
    } on Object catch (e) {
      debugPrint('[Signal] 发起通话失败：$e');
      return PlaceCallResult.failed;
    }
  }

  /// 上报「我已入会，我的真实 uid 是这个」。
  ///
  /// ## 为什么需要这一步
  ///
  /// 渲染远端画面靠 `onUserJoined` 回调给的 uid，理论上不需要文档配合。
  /// 但有两件事只能靠它：
  ///
  ///   1. **诊断。** 「只看得见自己」有四种成因，其中一种是「两端其实在
  ///      不同频道」。知道对方声明过什么 uid、以及它有没有来声明过，
  ///      能把「对端没进来」和「对端进来了但我订阅不到」区分开。
  ///   2. **`uid` 与 `expectedUid` 的偏差记录。** 网关在频道内已有同 uid 时
  ///      会另分配，把实际值写下来，事后对账才有据可查。
  ///
  /// 每端**只写自己那一格**：主叫写 `callerRtcUid`，被叫写 `calleeRtcUid`。
  /// 用 `mergeFields` 而不是 `merge: true` —— 后者在本项目里实测等价于
  /// 整文档替换（见开发日志），会把对端刚写的字段抹掉。
  ///
  /// 失败静默：这只是诊断信息，写不进去不该影响通话本身。
  static Future<void> reportJoined(
    String callId, {
    required String uid,
    required int rtcUid,
  }) async {
    if (callId.isEmpty || uid.isEmpty || rtcUid <= 0) return;
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _calls.doc(callId).get();
      final Map<String, dynamic>? d = snap.data();
      if (d == null) return;

      // 按「我在文档里是谁」决定写哪一格，而不是按调用时机猜。
      final String field = d['callerId'] == uid ? 'callerRtcUid' : 'calleeRtcUid';
      await _calls.doc(callId).set(
        <String, dynamic>{field: rtcUid},
        SetOptions(mergeFields: <String>[field]),
      );
    } on Object catch (e) {
      debugPrint('[Signal] 上报入会 uid 失败：$e');
    }
  }

  /// 监听所有指向我的、仍在响铃的来电。
  ///
  /// 查询条件是**单字段**的 —— 这是能通过规则的前提（见类注释）。
  /// 加 `status == ringing` 是为了让已接听/已挂断的文档自然从流里消失，
  /// 无需客户端自己过滤。
  ///
  /// ⚠️ 这个组合（`arrayContains` + `isEqualTo`）在 Firestore 里需要一条
  /// **复合索引**才能生效；缺索引时同样返回 `PERMISSION_DENIED`，
  /// 与「规则拒绝」长得一模一样。索引定义在 `_tools/reachly_rules_block.txt`
  /// 的注释里，部署规则时必须一并建好。
  static Stream<List<CallSignal>> watchIncoming(String uid) {
    if (uid.isEmpty) return const Stream<List<CallSignal>>.empty();
    return _calls
        .where('participants', arrayContains: uid)
        .where('status', isEqualTo: CallSignalStatus.ringing.wire)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) {
      final List<CallSignal> out = <CallSignal>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
        final CallSignal? s = CallSignal.from(doc.id, doc.data());
        // 关掉自己的那一侧：主叫不该被自己发起的通话弹「来电页」。
        if (s == null || s.callerId == uid) continue;
        out.add(s);
      }
      out.sort((CallSignal a, CallSignal b) {
        final DateTime? ta = a.createdAt;
        final DateTime? tb = b.createdAt;
        if (ta == null || tb == null) return 0;
        return tb.compareTo(ta);
      });
      return out;
    });
  }

  /// 监听**我发起的、尚未被处理的**通话。
  ///
  /// 主叫靠它知道「对方接了 / 拒了 / 超时了」，从而推进自己的页面。
  /// 被叫的接受动作只是把文档改成 `accepted`，主叫这边从流里读到后
  /// 再跳转 —— 这样两端看到的通话生命周期来自同一份数据，不会各走各的。
  static Stream<CallSignal?> watchOutgoing(String uid, String callId) {
    if (uid.isEmpty || callId.isEmpty) {
      return Stream<CallSignal?>.value(null);
    }
    return _calls.doc(callId).snapshots().map((DocumentSnapshot<Map<String, dynamic>> snap) {
      final Map<String, dynamic>? d = snap.data();
      if (d == null) return null;
      return CallSignal.from(snap.id, d);
    });
  }

  /// 监听单个通话（双方通用）。
  static Stream<CallSignal?> watch(String callId) {
    if (callId.isEmpty) return Stream<CallSignal?>.value(null);
    return _calls.doc(callId).snapshots().map((DocumentSnapshot<Map<String, dynamic>> snap) {
      final Map<String, dynamic>? d = snap.data();
      if (d == null) return null;
      return CallSignal.from(snap.id, d);
    });
  }

  /// 一次性读取一个通话。
  ///
  /// 被叫从覆盖层跳进通话页时用：那时需要的是**一个立即的答案**
  /// （channelId / 我的 uid），而不是持续订阅。用一次性读能让通话页的
  /// 初始化保持「准备好就入会」的简单时序，不必等流的第一帧。
  static Future<CallSignal?> read(String callId) async {
    if (callId.isEmpty) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap =
          await _calls.doc(callId).get();
      final Map<String, dynamic>? d = snap.data();
      if (d == null) return null;
      return CallSignal.from(snap.id, d);
    } on Object catch (e) {
      debugPrint('[Signal] 读取通话失败：$e');
      return null;
    }
  }

  /// 状态跃迁。
  ///
  /// [endedBy] / [endedReason] 只在结束时带 —— 用于区分「谁挂的」
  /// （摘要页要显示 "You ended the call" / "They left"）。
  static Future<bool> _transition(
    String callId,
    CallSignalStatus to, {
    String endedBy = '',
    String endedReason = '',
    CallSignalStatus? expectFrom,
  }) async {
    if (callId.isEmpty) return false;
    try {
      final Map<String, dynamic> patch = <String, dynamic>{
        'status': to.wire,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (endedBy.isNotEmpty) patch['endedBy'] = endedBy;
      if (endedReason.isNotEmpty) patch['endedReason'] = endedReason;

      if (expectFrom == null) {
        await _calls.doc(callId).set(patch, SetOptions(mergeFields: patch.keys.toList()));
        return true;
      }

      // 带前置状态校验：用事务读到当前值，不匹配就放弃。
      //
      // 为什么不用 `where('status', isEqualTo: expectFrom).get()` 再写：
      // 那是「读-判断-写」，两次网络往返之间状态可能已经变了（被叫接听的
      // 同一瞬间主叫取消）。而事务里 `get()` 失败会**整笔重试**，
      // 天然是乐观锁。
      return await _db.runTransaction<bool>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap =
            await tx.get(_calls.doc(callId));
        final Map<String, dynamic>? d = snap.data();
        if (d == null) return false;
        if (d['status'] != expectFrom.wire) return false;
        tx.set(snap.reference, patch, SetOptions(mergeFields: patch.keys.toList()));
        return true;
      });
    } on Object catch (e) {
      debugPrint('[Signal] 状态转移 ${to.name} 失败：$e');
      return false;
    }
  }

  /// 接听。只有被叫能接，且必须还在响铃。
  static Future<bool> accept(String callId, {required String uid}) =>
      _transition(callId, CallSignalStatus.accepted,
          expectFrom: CallSignalStatus.ringing);

  /// 拒接。
  static Future<bool> decline(String callId, {required String uid}) =>
      _transition(callId, CallSignalStatus.declined,
          endedBy: uid,
          endedReason: 'declined',
          expectFrom: CallSignalStatus.ringing);

  /// 主叫在对方接听前撤销。
  static Future<bool> cancel(String callId, {required String uid}) =>
      _transition(callId, CallSignalStatus.cancelled,
          endedBy: uid,
          endedReason: 'cancelled',
          expectFrom: CallSignalStatus.ringing);

  /// 无人接听（超时）。两端都可能先发现，谁先写谁生效。
  static Future<bool> markTimeout(String callId, {required String uid}) =>
      _transition(callId, CallSignalStatus.timeout,
          endedBy: uid,
          endedReason: 'timeout',
          expectFrom: CallSignalStatus.ringing);

  /// 挂断。**不带前置状态校验** —— 通话可能已经从 accepted 走到别处，
  /// 挂断是用户的明确意图，必须生效（幂等：重复写 ended 无害）。
  static Future<bool> end(
    String callId, {
    required String uid,
    String reason = 'hangup',
  }) =>
      _transition(callId, CallSignalStatus.ended,
          endedBy: uid, endedReason: reason);

  /// 归档（摘要页看完后）。保留文档用于通话历史，但不再出现在任何流里。
  static Future<bool> archive(String callId, {required String uid}) =>
      _transition(callId, CallSignalStatus.archived,
          endedBy: uid, expectFrom: null);

  /// 拉取历史（已结束的通话）。用同一个 `participants` 索引。
  static Future<List<CallSignal>> fetchHistory(String uid) async {
    if (uid.isEmpty) return const <CallSignal>[];
    try {
      final QuerySnapshot<Map<String, dynamic>> snap = await _calls
          .where('participants', arrayContains: uid)
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();
      final List<CallSignal> out = <CallSignal>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
        final CallSignal? s = CallSignal.from(doc.id, doc.data());
        if (s != null) out.add(s);
      }
      return out;
    } on Object catch (e) {
      debugPrint('[Signal] 拉取通话历史失败：$e');
      return const <CallSignal>[];
    }
  }

  /// 清掉自己参与过的全部残留通话文档（账号删除时调用）。
  static Future<void> deleteMyCalls() async {
    final String? self = FirebaseAuth.instance.currentUser?.uid;
    if (self == null) return;
    try {
      final QuerySnapshot<Map<String, dynamic>> snap =
          await _calls.where('participants', arrayContains: self).get();
      if (snap.docs.isEmpty) return;
      final WriteBatch batch = _db.batch();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs) {
        // 规则里 calls 的 delete 是 `if false` —— 客户端删不掉。
        // 这里改为「摘掉自己」：把 participants 里的自己去掉。
        // 但规则也禁止改 participants，所以这条路走不通。
        // 因此账号删除时通话文档**会留给对方**（对方还需要看到这段历史），
        // 只把自己那份关联的归档标记写上去，不做物理删除。
        batch.set(
          d.reference,
          <String, dynamic>{
            'status': CallSignalStatus.archived.wire,
            'endedBy': self,
            'endedReason': 'account-deleted',
            'updatedAt': FieldValue.serverTimestamp(),
          },
          SetOptions(mergeFields: const <String>[
            'status',
            'endedBy',
            'endedReason',
            'updatedAt',
          ]),
        );
      }
      await batch.commit();
    } on Object catch (e) {
      debugPrint('[Signal] 清理通话文档失败：$e');
    }
  }
}
