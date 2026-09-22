import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../config/env.dart';
import '../models/user.dart';

/// Firestore 云端同步层（多租户 `apps/reachly/...`）。
///
/// 设计取舍：**本地优先，云端镜像**。
///   - 读路径永远走 SharedPreferences（同步、无网络依赖、冷启动不白屏）
///   - 写路径先落本地，再异步推云端；推送失败只记日志，不回滚本地
///   - 这样离线可用，且不会因为网络抖动丢掉用户刚赚到的进度
///
/// 为什么不做「云端权威」：MVP 无 Cloud Functions，判定在客户端。
/// 云端权威需要服务端复核判定，否则客户端照样能伪造 —— 那就只是把
/// 假数据从本地搬到了云端。当前定位是**跨设备延续 + 备份**。
///
/// 域名空间安全边界（与已部署的规则一致）：
///   - 模板集合 quests / achievements 只读，客户端写会被拒
///   - 用户集合 docId 必须内嵌自己的 uid
///   - counters 只能单调递增，call_records 创建后不可改
class FirestoreSync {
  FirestoreSync._(this._firestore, this._uid);

  final FirebaseFirestore _firestore;
  final String _uid;

  /// 建立云端连接。**只认已登录的账号** —— 没有用户就返回 null，
  /// 应用以纯本地模式运行，等登录完成后再连（见 `completeSignIn`）。
  ///
  /// 这里曾经在没有用户时 `signInAnonymously()` 造一个匿名账号。那是开发期
  /// 的便利，但它会把数据写进一个**匿名账号**名下，而且本对象的 `_uid`
  /// 在连接时就固定了 —— 用户随后登录换成真 uid 也不会更新，
  /// 于是写入继续落到匿名账号里，全程不报错。
  static Future<FirestoreSync?> connect() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return FirestoreSync._(FirebaseFirestore.instance, user.uid);
    } on Object catch (e) {
      debugPrint('Firestore 不可用，降级为纯本地：$e');
      return null;
    }
  }

  String get uid => _uid;

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      _firestore.doc('apps/${Env.appNamespace}/user_stats/$_uid');

  CollectionReference<Map<String, dynamic>> get _questProgress =>
      _firestore.collection('apps/${Env.appNamespace}/quest_progress');

  CollectionReference<Map<String, dynamic>> get _callRecords =>
      _firestore.collection('apps/${Env.appNamespace}/call_records');

  CollectionReference<Map<String, dynamic>> get _userAchievements =>
      _firestore.collection('apps/${Env.appNamespace}/user_achievements');

  CollectionReference<Map<String, dynamic>> get _counters =>
      _firestore.collection('apps/${Env.appNamespace}/counters');

  // ── 读：仅用于「本机没数据时从云端回填」──────────────────
  /// 拉取云端统计；本机已有数据时返回 null（本地优先，云端不覆盖本地）。
  Future<UserStats?> fetchStats({required bool hasLocalData}) async {
    if (hasLocalData) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _userDoc.get();
      final Map<String, dynamic>? data = snap.data();
      if (data == null) return null;
      return UserStats(
        streakDays: (data['streakDays'] as num?)?.toInt() ?? 0,
        maxStreakDays: (data['maxStreakDays'] as num?)?.toInt() ?? 0,
        totalCalls: (data['totalCalls'] as num?)?.toInt() ?? 0,
        totalDurationSec: (data['totalDurationSec'] as num?)?.toInt() ?? 0,
        distinctFriendsCalled: (data['distinctFriendsCalled'] as num?)?.toInt() ?? 0,
        emberBalance: (data['emberBalance'] as num?)?.toInt() ?? 0,
        totalEmberEarned: (data['totalEmberEarned'] as num?)?.toInt() ?? 0,
        totalXp: (data['totalXp'] as num?)?.toInt() ?? 0,
      );
    } on Object catch (e) {
      debugPrint('拉取云端统计失败：$e');
      return null;
    }
  }

  /// ⚠️ 好友的云端同步**不在这里**。
  ///
  /// 早期实现在此处把好友写进 `users/{uid}/friends` 子集合。该模型已被废弃：
  ///   - 它是**单向**的，A 加不了 B 的列表，无法支撑「双方互拨」；
  ///   - 规则集末尾的 fail-closed 兜底（`apps/reachly/{unlisted}/{docId}`）
  ///     会**遮蔽**这个子集合路径并一律拒绝，写入必然失败且只打在 debugPrint；
  ///   - 现象是「界面有好友、云端一行都没有」，排查成本极高。
  ///
  /// 现在好友关系统一由 `AccountService` 管理，落在顶层
  /// `apps/reachly/friendships/{pairId}`（双向共享文档，两端读同一个 id）。
  /// 读走 `AccountService.fetchFriends()`，写走 `addFriendByCode` / `removeFriend`。
  /// 本地列表由 `saveFriends` / `overwriteFriendsLocally` 落盘，不再回推云端
  /// （回推是回声写，还会覆盖掉 bondScore 等本地判定字段）。

  // ── 写：全部 fire-and-forget，失败不打断用户操作 ──────────

  /// 统计文档整体覆盖（数值由客户端判定产生）。
  ///
  /// 用 set(merge) 而非 update：首次通话时云端还没有这一行，
  /// update 会因文档不存在直接失败。
  Future<void> pushStats(UserStats stats) => _guard(() async {
        await _userDoc.set(<String, dynamic>{
          'streakDays': stats.streakDays,
          'maxStreakDays': stats.maxStreakDays,
          'totalCalls': stats.totalCalls,
          'totalDurationSec': stats.totalDurationSec,
          'distinctFriendsCalled': stats.distinctFriendsCalled,
          'emberBalance': stats.emberBalance,
          'totalEmberEarned': stats.totalEmberEarned,
          'totalXp': stats.totalXp,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

  /// 任务进度：docId 必须是 `{uid}_{questId}_{periodStart}`，与规则一致。
  Future<void> pushQuestProgress(QuestProgress progress, String periodKey) =>
      _guard(() async {
        await _questProgress
            .doc('${_uid}_${progress.questId}_$periodKey')
            .set(<String, dynamic>{
          'questId': progress.questId,
          'completedCount': progress.completedCount,
          'accumulatedValue': progress.accumulatedValue,
          'periodStart': progress.periodStart.millisecondsSinceEpoch,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

  /// 通话记录：只创建不可改（规则已收严 update/delete）。
  ///
  /// docId 用「uid_时间戳」，不用 uuid —— 规则校验前缀只需字符串前缀，
  /// 时间戳天然单调，排查时也一眼能看出先后顺序。
  Future<void> pushCallRecord({
    required String friendId,
    required String friendName,
    required int durationSec,
    required String mediaType,
    required bool passed,
    required String questId,
    required DateTime startedAt,
  }) =>
      _guard(() async {
        final String callId = '${_uid}_${startedAt.millisecondsSinceEpoch}';
        await _callRecords.doc(callId).set(<String, dynamic>{
          'friendId': friendId,
          'friendName': friendName,
          'durationSec': durationSec,
          'mediaType': mediaType,
          'passed': passed,
          'questId': questId,
          'startedAt': startedAt.millisecondsSinceEpoch,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });

  /// 成就进度：docId 必须是 `{uid}_{code}`。
  Future<void> pushAchievementProgress(Map<String, int> progress) =>
      _guard(() async {
        if (progress.isEmpty) return;
        final WriteBatch batch = _firestore.batch();
        progress.forEach((String code, int value) {
          batch.set(
            _userAchievements.doc('${_uid}_$code'),
            <String, dynamic>{
              'code': code,
              'progress': value,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        });
        await batch.commit();
      });

  /// 解锁的成就：单独写 unlocked 标记，便于云端查询「已解锁清单」。
  Future<void> pushUnlocked(Set<String> codes) => _guard(() async {
        if (codes.isEmpty) return;
        final WriteBatch batch = _firestore.batch();
        for (final String code in codes) {
          batch.set(
            _userAchievements.doc('${_uid}_$code'),
            <String, dynamic>{
              'code': code,
              'unlocked': true,
              'unlockedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        }
        await batch.commit();
      });

  /// 频控计数器：docId 必须是 `{uid}_{scope}_{periodKey}`，且数值单调递增。
  Future<void> pushCounters(RateLimitCounters counters, String periodKey) =>
      _guard(() async {
        final DocumentReference<Map<String, dynamic>> ref =
            _counters.doc('${_uid}_daily_$periodKey');
        final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
        final Map<String, dynamic>? existing = snap.data();

        // 单调递增：云端已有的值更大时保留云端值（可能是别的设备涨上去的）。
        final int daily = _maxOf(
          counters.userDailyQuests,
          (existing?['userDailyQuests'] as num?)?.toInt(),
        );
        final int weekly = _maxOf(
          counters.userWeeklyQuests,
          (existing?['userWeeklyQuests'] as num?)?.toInt(),
        );
        await ref.set(<String, dynamic>{
          'userDailyQuests': daily,
          'userWeeklyQuests': weekly,
          'pairDaily': counters.pairDaily,
          'pairWeekly': counters.pairWeekly,
          'periodKey': periodKey,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

  /// 账号删除：清云端个人数据。
  ///
  /// 模板集合（quests/achievements）是共享的，绝不能删。
  /// 逐集合删子文档而非递归删父文档 —— 规则里 `users/{uid}` 只允许
  /// 删自己的文档，递归删需要为每个子集合单独授权。
  Future<void> deleteRemoteData() => _guard(() async {
        for (final String path in <String>[
          'quest_progress',
          'call_records',
          'user_achievements',
        ]) {
          final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
              .collection('apps/${Env.appNamespace}/$path')
              .where(FieldPath.documentId, isGreaterThanOrEqualTo: '${_uid}_')
              .where(FieldPath.documentId, isLessThan: '${_uid}_\uf8ff')
              .get();
          if (snap.docs.isEmpty) continue;
          final WriteBatch batch = _firestore.batch();
          for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs) {
            batch.delete(d.reference);
          }
          await batch.commit();
        }

        // 好友子集合
        final QuerySnapshot<Map<String, dynamic>> friends = await _firestore
            .collection('apps/${Env.appNamespace}/users/$_uid/friends')
            .get();
        if (friends.docs.isNotEmpty) {
          final WriteBatch batch = _firestore.batch();
          for (final QueryDocumentSnapshot<Map<String, dynamic>> d in friends.docs) {
            batch.delete(d.reference);
          }
          await batch.commit();
        }

        // 统计主文档
        await _userDoc.delete().catchError((Object _) {});
      });

  static int _maxOf(int local, int? remote) {
    if (remote == null) return local;
    return remote > local ? remote : local;
  }

  /// 统一异常兜底：云端同步失败不能影响本地体验。
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e) {
      debugPrint('云端同步失败（本地数据不受影响）：$e');
    }
  }
}
