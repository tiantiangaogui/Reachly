import io

p = "lib/core/providers/reachly_providers.dart"
s = io.open(p, encoding="utf-8").read()

# 1) ReachlyData 增加商店字段
if "shopItems" not in s:
    s = s.replace(
        """    this.challenge,
    this.challengeClaimed = false,
  });""",
        """    this.challenge,
    this.challengeClaimed = false,
    this.shopItems = const <ShopItem>[],
    this.ownedItems = const <String>{},
    this.equipped = const <String, String>{},
  });""",
        1,
    )
    s = s.replace(
        """  /// 完成奖励是否已经发过（幂等键在 store）。
  final bool challengeClaimed;""",
        """  /// 完成奖励是否已经发过（幂等键在 store）。
  final bool challengeClaimed;

  /// 商店目录（配置缺失时为空，商店页显示空态）。
  final List<ShopItem> shopItems;

  /// 已买断的装扮 id。
  final Set<String> ownedItems;

  /// 已装备：slotKey → itemId。
  final Map<String, String> equipped;

  /// 当前等级（由累计 XP 反推，和任务解锁用同一套规则）。
  int get level => LevelSystem.levelForXp(stats.totalXp);""",
        1,
    )

    # build() 加载目录与库存
    s = s.replace(
        """    final WeeklyChallenge? challenge = challengeConfig.forDate(DateTime.now());""",
        """    final WeeklyChallenge? challenge = challengeConfig.forDate(DateTime.now());
    final List<ShopItem> shopItems = await _store.loadShopCatalog();""",
        1,
    )
    s = s.replace(
        """      challenge: challenge,
      challengeClaimed: challenge != null &&
          _store.challengeClaimedWeeks.contains(challenge.weekKey),
    );""",
        """      challenge: challenge,
      challengeClaimed: challenge != null &&
          _store.challengeClaimedWeeks.contains(challenge.weekKey),
      shopItems: shopItems,
      ownedItems: _store.ownedItems,
      equipped: _store.equippedItems,
    );""",
        1,
    )

# 2) 购买 / 装备
if "buyShopItem" not in s:
    anchor = "  /// 领取本周挑战的完成奖励（§13.5.1）。"
    methods = '''  /// 购买装扮（§13.5.3）。
  ///
  /// **先发货再扣款**：SharedPreferences 没有事务，两步之间理论上可能中断。
  /// 顺序选「先写 inventory 再写余额」——最坏情况是用户白得一件，
  /// 反过来则是付了钱没东西，那才是不能接受的。
  Future<PurchaseOutcome> buyShopItem(String itemId) async {
    final ReachlyData current = state.requireValue;
    final ShopItem? item =
        current.shopItems.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return PurchaseOutcome.unknownItem;
    if (current.ownedItems.contains(itemId)) {
      return PurchaseOutcome.alreadyOwned;
    }
    if (current.level < item.minLevel) return PurchaseOutcome.levelLocked;
    if (current.stats.emberBalance < item.price) {
      return PurchaseOutcome.insufficientEmber;
    }

    final Set<String> owned = <String>{...current.ownedItems, itemId};
    await _store.saveOwnedItems(owned);
    final UserStats stats = current.stats.copyWith(
      emberBalance: current.stats.emberBalance - item.price,
    );
    await _store.saveStats(stats);

    // 该槽位还没装备过就自动装上，省掉「买了还要再点一次」。
    final Map<String, String> equipped = <String, String>{...current.equipped};
    equipped.putIfAbsent(shopSlotKey(item.slot), () => itemId);
    if (equipped[shopSlotKey(item.slot)] == itemId) {
      await _store.saveEquipped(equipped);
    }

    state = AsyncData(_withShop(current, stats: stats, owned: owned, equipped: equipped));
    return PurchaseOutcome.success;
  }

  /// 装备一件已购买的装扮（同槽位互斥）。
  Future<bool> equipShopItem(String itemId) async {
    final ReachlyData current = state.requireValue;
    final ShopItem? item =
        current.shopItems.where((i) => i.id == itemId).firstOrNull;
    if (item == null || !current.ownedItems.contains(itemId)) return false;
    final Map<String, String> equipped = <String, String>{...current.equipped};
    equipped[shopSlotKey(item.slot)] = itemId;
    await _store.saveEquipped(equipped);
    state = AsyncData(_withShop(current, equipped: equipped));
    return true;
  }

  ReachlyData _withShop(
    ReachlyData base, {
    UserStats? stats,
    Set<String>? owned,
    Map<String, String>? equipped,
  }) {
    return ReachlyData(
      stats: stats ?? base.stats,
      friends: base.friends,
      quests: base.quests,
      achievements: base.achievements,
      progress: base.progress,
      questProgress: base.questProgress,
      unlocked: base.unlocked,
      achievementProgress: base.achievementProgress,
      counters: base.counters,
      callHistory: base.callHistory,
      challenge: base.challenge,
      challengeClaimed: base.challengeClaimed,
      shopItems: base.shopItems,
      ownedItems: owned ?? base.ownedItems,
      equipped: equipped ?? base.equipped,
    );
  }

'''
    assert anchor in s
    s = s.replace(anchor, methods + anchor, 1)

    if "models/shop_item.dart" not in s:
        s = s.replace(
            "import '../models/user.dart';",
            "import '../models/shop_item.dart';\nimport '../models/user.dart';",
            1,
        )

# 3) 结算重建时也要保留商店字段（否则打完电话商店状态丢）
s = s.replace(
    """      challenge: current.challenge,
      challengeClaimed: current.challengeClaimed,
    ));

    return newly;""",
    """      challenge: current.challenge,
      challengeClaimed: current.challengeClaimed,
      shopItems: current.shopItems,
      ownedItems: current.ownedItems,
      equipped: current.equipped,
    ));

    return newly;""",
    1,
)
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("provider shop ok")
