import io

p = "lib/core/repository/reachly_store.dart"
s = io.open(p, encoding="utf-8").read()

if "loadShopCatalog" not in s:
    s = s.replace(
        "  static const String _kChallengeClaimed = 'reachly.challenge_claimed';",
        """  static const String _kChallengeClaimed = 'reachly.challenge_claimed';

  /// 已购买的装扮 id（买断制，永久拥有）。
  static const String _kShopOwned = 'reachly.shop_owned';

  /// 已装备：slotKey → itemId（每个槽位一件）。
  static const String _kShopEquipped = 'reachly.shop_equipped';""",
        1,
    )

    anchor = "  Future<List<Achievement>> loadAchievementTemplates() async {"
    block = """  /// 商店目录（`assets/config/shop_items.json`）。
  Future<List<ShopItem>> loadShopCatalog() async {
    try {
      final String raw =
          await rootBundle.loadString('assets/config/shop_items.json');
      final Map<String, dynamic> json =
          jsonDecode(raw) as Map<String, dynamic>;
      return ((json['items'] as List?) ?? const [])
          .map((e) => ShopItem.fromJson((e as Map).cast<String, dynamic>()))
          .whereType<ShopItem>()
          .toList();
    } catch (_) {
      // 目录缺失时商店显示为空，不影响其它页面。
      return const <ShopItem>[];
    }
  }

  Set<String> get ownedItems =>
      (_prefs.getStringList(_kShopOwned) ?? const <String>[]).toSet();

  Future<void> saveOwnedItems(Set<String> ids) async {
    await _prefs.setStringList(_kShopOwned, ids.toList());
  }

  Map<String, String> get equippedItems {
    final String? raw = _prefs.getString(_kShopEquipped);
    if (raw == null) return <String, String>{};
    final Map<String, dynamic> json =
        (jsonDecode(raw) as Map).cast<String, dynamic>();
    return json.map((k, v) => MapEntry(k, v.toString()));
  }

  Future<void> saveEquipped(Map<String, String> equipped) async {
    await _prefs.setString(_kShopEquipped, jsonEncode(equipped));
  }

"""
    assert anchor in s
    s = s.replace(anchor, block + anchor, 1)

    if "models/shop_item.dart" not in s:
        s = s.replace(
            "import '../models/quest.dart';",
            "import '../models/quest.dart';\nimport '../models/shop_item.dart';",
            1,
        )
io.open(p, "w", encoding="utf-8", newline="\n").write(s)
print("store shop ok")
