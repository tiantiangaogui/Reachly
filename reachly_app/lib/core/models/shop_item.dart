import 'package:flutter/material.dart';

/// 装扮槽位（§13.5.3）。每个槽位同时只能装备一件。
enum ShopSlot { theme, callFrame, avatarFrame, nameColor }

ShopSlot? shopSlotFrom(String? raw) => switch (raw) {
      'theme' => ShopSlot.theme,
      'callFrame' => ShopSlot.callFrame,
      'avatarFrame' => ShopSlot.avatarFrame,
      'nameColor' => ShopSlot.nameColor,
      _ => null,
    };

String shopSlotKey(ShopSlot slot) => switch (slot) {
      ShopSlot.theme => 'theme',
      ShopSlot.callFrame => 'callFrame',
      ShopSlot.avatarFrame => 'avatarFrame',
      ShopSlot.nameColor => 'nameColor',
    };

/// 一件可购买的装扮。
///
/// ## 为什么用渐变色而不是图片
///
/// 首批 12 件如果都配图，包体 + 每个语种的美术返工，而 v1.1 的验证目标
/// 是「Ember 有没有出口」，不是「皮肤够不够炫」。用 accent/accent2 两个色
/// 渲染渐变，既能看到效果，也不会出现缺图占位。
class ShopItem {
  const ShopItem({
    required this.id,
    required this.slot,
    required this.nameKey,
    required this.price,
    required this.minLevel,
    required this.rarity,
    required this.accent,
    required this.accent2,
  });

  final String id;
  final ShopSlot slot;

  /// 文案键：由 UI 层查 l10n（配置里不存中文/英文，避免一份文案存 7 遍）。
  final String nameKey;
  final int price;
  final int minLevel;
  final String rarity;
  final String accent;
  final String accent2;

  Color get accentColor => _hex(accent);
  Color get accentColor2 => _hex(accent2);

  Gradient get gradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[accentColor, accentColor2],
      );

  static Color _hex(String v) {
    final String h = v.replaceFirst('#', '');
    final int value = int.tryParse(h, radix: 16) ?? 0xE6E0D8;
    return Color(0xFF000000 | value);
  }

  static ShopItem? fromJson(Map<String, dynamic> json) {
    final ShopSlot? slot = shopSlotFrom(json['slot'] as String?);
    final String? id = json['id'] as String?;
    if (slot == null || id == null || id.isEmpty) return null;
    return ShopItem(
      id: id,
      slot: slot,
      nameKey: (json['name_key'] as String?) ?? id,
      price: (json['price'] as num?)?.toInt() ?? 0,
      minLevel: (json['min_level'] as num?)?.toInt() ?? 1,
      rarity: (json['rarity'] as String?) ?? 'common',
      accent: (json['accent'] as String?) ?? '#E6E0D8',
      accent2: (json['accent2'] as String?) ?? '#C9BFB2',
    );
  }
}

/// 购买结果：UI 只认这几种，避免把「余额不足」和「等级不够」混成同一句提示。
enum PurchaseOutcome {
  success,

  /// 余额不够（差额由 UI 算，不放在结果里）。
  insufficientEmber,

  /// 等级不够。
  levelLocked,

  /// 已经拥有（幂等：重复点击不该扣第二次）。
  alreadyOwned,

  /// 商品不存在（配置改过 / 下架）。
  unknownItem,
}
