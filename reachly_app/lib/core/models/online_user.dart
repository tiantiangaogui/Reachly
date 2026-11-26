import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';

/// 在线用户目录里的一条。
///
/// **只包含允许公开展示的字段**（昵称 / 头像 / 最后活跃时间）。
/// 邮箱、条款版本、设置这些私有信息仍然只在仅本人可读的 `users/{uid}` 里。
@immutable
class OnlineUser {
  const OnlineUser({
    required this.uid,
    required this.displayName,
    required this.lastActiveAt,
    this.avatarUrl = '',
  });

  final String uid;
  final String displayName;
  final String avatarUrl;
  final DateTime lastActiveAt;

  /// 距上次心跳多久（列表里显示「刚刚 / 3 分钟前」）。
  Duration get idle => DateTime.now().difference(lastActiveAt);
}

/// 「谁在线」的公开目录。
///
/// ## 为什么新开一个集合，而不是读 `users/{uid}`
///
/// `users/{uid}` 是**仅本人可读**的（这是刻意的隐私设计，friends 列表里的
/// 名字都是冗余在关系文档里的）。要列出其他人，只能另开一个只放公开字段的
/// 集合，否则放宽 `users` 会把邮箱、条款版本等一起暴露。
///
/// 路径：`apps/<ns>/directory/{uid}`，字段：
///   - displayName / avatarUrl：公开信息
///   - lastActiveAt：心跳时间（服务端时间戳）
///   - discoverable：是否允许出现在列表里（默认 true，见设置页开关）
class OnlineDirectory {
  OnlineDirectory._();

  /// 「在线」的判定窗口。心跳间隔 2 分钟，窗口取 5 分钟留两次容错。
  static const Duration onlineWindow = Duration(minutes: 5);

  /// 心跳间隔。
  static const Duration heartbeatInterval = Duration(minutes: 2);

  static CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('apps/${Env.appNamespace}/directory');

  /// 写一次心跳（upsert）。失败只记日志：在线列表是锦上添花，
  /// 绝不能因为网络抖动影响主流程。
  static Future<void> touch({
    required String uid,
    required String displayName,
    required String avatarUrl,
    bool discoverable = true,
  }) async {
    if (uid.isEmpty) return;
    try {
      await _col.doc(uid).set(<String, dynamic>{
        'displayName': displayName,
        'avatarUrl': avatarUrl,
        'lastActiveAt': FieldValue.serverTimestamp(),
        'discoverable': discoverable,
      }, SetOptions(merge: true));
    } on Object catch (e) {
      debugPrint('[Presence] 心跳写入失败（不影响使用）：$e');
    }
  }

  /// 最近活跃的人，按心跳时间倒序（新上线在前）。
  ///
  /// 用 `where + orderBy` 同一字段：单字段索引即可服务，**不需要复合索引**。
  /// `discoverable` 在客户端过滤（写进查询会要求复合索引，且默认就是 true）。
  ///
  /// 一次性读取而不是 `snapshots()`：在线列表是「进入页面时看一眼」的场景，
  /// 用拉取 + 下拉刷新足够，也避免长连接的开销与错误处理复杂度。
  static Future<List<OnlineUser>> fetchRecent({String excludeUid = ''}) async {
    try {
      final DateTime since = DateTime.now().subtract(onlineWindow);
      final QuerySnapshot<Map<String, dynamic>> snap = await _col
          .where('lastActiveAt', isGreaterThan: Timestamp.fromDate(since))
          .orderBy('lastActiveAt', descending: true)
          .limit(50)
          .get();

      final List<OnlineUser> out = <OnlineUser>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
        if (doc.id == excludeUid) continue;
        final Map<String, dynamic> data = doc.data();
        if (data['discoverable'] == false) continue;
        final Object? raw = data['lastActiveAt'];
        // 刚写入的文档在本地快照里可能还没有服务端时间戳。
        if (raw is! Timestamp) continue;
        final String name = (data['displayName'] as String?)?.trim() ?? '';
        if (name.isEmpty) continue;
        out.add(OnlineUser(
          uid: doc.id,
          displayName: name,
          avatarUrl: (data['avatarUrl'] as String?) ?? '',
          lastActiveAt: raw.toDate(),
        ));
      }
      return out;
    } on Object catch (e) {
      // 缺索引 / 未认证 / 规则拒绝 都会走到这里。原始异常必须留下：
      // 缺索引的报错文本里带一个可点的建索引链接，丢掉就只能靠猜。
      debugPrint('[Presence] 读取在线列表失败：${e.runtimeType} :: $e');
      return const <OnlineUser>[];
    }
  }
}
