/// 好友同步的判定规则。
///
/// ## 为什么单独成文件
///
/// 「云端查询成功且结果为空」与「查询失败」在界面上**长得一模一样**（都是空
/// 列表），语义却完全相反：前者意味着该清，后者绝不能清 —— 把权限错误当成
/// 「这人没有好友」处理，等于把用户的好友列表删掉。
///
/// 这段判断原先只以 `if` 的形式长在 `ReachlyDataNotifier.syncFriendsFromCloud`
/// 里，而 `friends_sync_semantics_test` 为了测它，在测试里**复刻了一份**同样的
/// if 链。副本与实现可以各自漂移：改了一边另一边照样绿，线上删了用户好友也没人
/// 知道。所以把规则抽成纯函数，让测试盯住**唯一那份实现**。
///
/// 与 `BondRules.advance` 同样的理由：规则只有一处，调用方可以有多个。
enum EmptyFriendsAction {
  /// 查询失败（权限 / 网络 / 索引）。**本地数据一定不动。**
  keep,

  /// 查询成功、云端确实为空，且调用方明确要求清空
  /// （只有「我主动解除」与「我刚建立关系」会传 `deleteOnEmpty: true`）。
  clear,

  /// 查询成功、云端为空，但调用方没要求清空（例如下拉刷新）。
  nothing,
}

class FriendSyncRules {
  const FriendSyncRules._();

  /// 云端返回空列表时的处置。
  ///
  /// [succeeded] 来自 `FriendsFetchResult` —— 它区分了「查到了空」和「没查成」，
  /// 这个标志是整条判断的**前提**：没有它就只能靠列表长度猜，必然出错。
  static EmptyFriendsAction decideOnEmpty({
    required bool succeeded,
    required bool deleteOnEmpty,
    required bool hasLocalFriends,
  }) {
    if (!succeeded) return EmptyFriendsAction.keep;
    if (deleteOnEmpty && hasLocalFriends) return EmptyFriendsAction.clear;
    return EmptyFriendsAction.nothing;
  }
}
