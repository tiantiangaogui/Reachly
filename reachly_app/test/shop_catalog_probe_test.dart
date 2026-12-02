import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/models/shop_item.dart';

/// 商店目录的守门用例（§13.5.3）。
///
/// 目录是 JSON，最容易出的不是逻辑错，而是**数据错**：漏一个 name_key
/// 界面就显示成 key、价格写错一个 0 就把经济打穿、id 重复导致买一件送两件。
/// 这些在真机上很难一眼看出来，所以用测试钉住。
void main() {
  final Map<String, dynamic> json =
      jsonDecode(File('assets/config/shop_items.json').readAsStringSync())
          as Map<String, dynamic>;
  final List<Map<String, dynamic>> raw =
      (json['items'] as List).cast<Map<String, dynamic>>();
  final List<ShopItem> items = raw
      .map((e) => ShopItem.fromJson(e))
      .whereType<ShopItem>()
      .toList();

  group('[商店] 目录完整性', () {
    test('12 件商品，全部能解析（槽位缺失的会被丢弃，所以数量必须对上）', () {
      expect(raw.length, 12);
      expect(items.length, 12, reason: '有商品因 slot/id 缺失被丢弃');
    });

    test('id 唯一（重复会导致「买一件送两件」）', () {
      final Set<String> ids = items.map((i) => i.id).toSet();
      expect(ids.length, items.length);
    });

    test('四个槽位都有货：主题 4 / 通话挂件 4 / 头像框 3 / 名字颜色 1', () {
      int count(ShopSlot s) => items.where((i) => i.slot == s).length;
      expect(count(ShopSlot.theme), 4);
      expect(count(ShopSlot.callFrame), 4);
      expect(count(ShopSlot.avatarFrame), 3);
      expect(count(ShopSlot.nameColor), 1);
    });

    test('每个 name_key 都在 ARB 里（否则界面会露出 key 本身）', () {
      final Map<String, dynamic> arb = jsonDecode(
              File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      for (final ShopItem item in items) {
        expect(arb.containsKey(item.nameKey), isTrue,
            reason: '${item.id} 的 name_key=${item.nameKey} 不在 app_en.arb');
      }
    });
  });

  group('[商店] 定价区间（§13.5.3）', () {
    test('主题 600–1200', () {
      for (final ShopItem i in items.where((i) => i.slot == ShopSlot.theme)) {
        expect(i.price, inInclusiveRange(600, 1200), reason: i.id);
      }
    });

    test('通话挂件 400–900', () {
      for (final ShopItem i
          in items.where((i) => i.slot == ShopSlot.callFrame)) {
        expect(i.price, inInclusiveRange(400, 900), reason: i.id);
      }
    });

    test('头像框 300–600（首件 300：让新人第 1-2 周就能买到东西）', () {
      final List<ShopItem> frames =
          items.where((i) => i.slot == ShopSlot.avatarFrame).toList();
      for (final ShopItem i in frames) {
        expect(i.price, inInclusiveRange(300, 600), reason: i.id);
      }
      expect(frames.map((i) => i.price).reduce((a, b) => a < b ? a : b), 300);
    });

    test('名字颜色 500', () {
      final ShopItem i =
          items.firstWhere((i) => i.slot == ShopSlot.nameColor);
      expect(i.price, 500);
    });

    test('等级门槛不超过当前等级上限（50）', () {
      for (final ShopItem i in items) {
        expect(i.minLevel, inInclusiveRange(1, 50), reason: i.id);
      }
    });
  });

  group('[商店] 视觉与购买路径', () {
    test('accent 能解析成颜色（写错格式会渲染成全黑）', () {
      for (final ShopItem i in items) {
        expect(i.accentColor.a, 1.0, reason: i.id);
        expect(i.accentColor.r + i.accentColor.g + i.accentColor.b,
            greaterThan(0.0), reason: '${i.id} 渲染成纯黑');
      }
    });

    test('购买先写库存再扣余额（断电时宁可白送，不可白扣）', () {
      final String providers =
          File('lib/core/providers/reachly_providers.dart').readAsStringSync();
      // 只看 buyShopItem 这一段：文件里别的方法（如领取挑战奖励）也有 saveStats，
      // 全局 indexOf 会取到它们，导致断言假失败。
      final int start = providers.indexOf('Future<PurchaseOutcome> buyShopItem');
      expect(start, greaterThan(0));
      final int end = providers.indexOf('Future<bool> equipShopItem', start);
      final String body = providers.substring(start, end);
      final int saveOwned = body.indexOf('await _store.saveOwnedItems(owned)');
      final int saveStats = body.indexOf('await _store.saveStats(stats)');
      expect(saveOwned, greaterThan(0));
      expect(saveStats, greaterThan(saveOwned),
          reason: '扣款必须在发货之后，否则崩在中间用户会付了钱没东西');
    });

    test('UI 不直接改余额（只调 buyShopItem）', () {
      final String page =
          File('lib/features/shop/shop_page.dart').readAsStringSync();
      expect(page.contains('buyShopItem'), isTrue);
      expect(page.contains('emberBalance:'), isFalse);
    });
  });
}
