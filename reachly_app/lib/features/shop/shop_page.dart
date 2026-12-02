import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/models/shop_item.dart';
import '../../core/providers/reachly_providers.dart';
import '../../l10n/app_localizations.dart';

/// 个人空间商店（§13.5.3）。
///
/// ## 为什么只有「买断 + 装备」，没有别的
///
/// Ember 是**赚来的**货币，商店是它唯一的出口。v1.1 不做租赁、不做订阅外观、
/// 不做赠送交易：一旦涉及现金或交易，就要走 IAP 与合规（§11.1 / §6.2）。
class ShopPage extends ConsumerWidget {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    final AsyncValue<ReachlyData> async = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      appBar: AppBar(
        backgroundColor: ReachlyColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ReachlyColors.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          l10n.shopTitle,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: ReachlyColors.ink,
          ),
        ),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.friendsConnError)),
        data: (ReachlyData data) {
          if (data.shopItems.isEmpty) {
            return Center(
              child: Text(
                l10n.shopEmpty,
                style: const TextStyle(color: ReachlyColors.inkSecondary),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: <Widget>[
              _BalanceHeader(ember: data.stats.emberBalance),
              for (final ShopSlot slot in ShopSlot.values) ...<Widget>[
                _SectionTitle(text: _slotLabel(l10n, slot)),
                _SlotGrid(
                  data: data,
                  slot: slot,
                  items: data.shopItems.where((i) => i.slot == slot).toList(),
                ),
                const SizedBox(height: 18),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _slotLabel(AppL10n l10n, ShopSlot slot) => switch (slot) {
        ShopSlot.theme => l10n.shopSlotTheme,
        ShopSlot.callFrame => l10n.shopSlotCallFrame,
        ShopSlot.avatarFrame => l10n.shopSlotAvatarFrame,
        ShopSlot.nameColor => l10n.shopSlotNameColor,
      };
}

String shopItemName(AppL10n l10n, ShopItem item) => switch (item.nameKey) {
      'shopItemThemeMorningMist' => l10n.shopItemThemeMorningMist,
      'shopItemThemeNightSail' => l10n.shopItemThemeNightSail,
      'shopItemThemeWarmWood' => l10n.shopItemThemeWarmWood,
      'shopItemThemeSnowfield' => l10n.shopItemThemeSnowfield,
      'shopItemFrameEmber' => l10n.shopItemFrameEmber,
      'shopItemFrameTide' => l10n.shopItemFrameTide,
      'shopItemFrameMoss' => l10n.shopItemFrameMoss,
      'shopItemFrameGold' => l10n.shopItemFrameGold,
      'shopItemAvatarRing' => l10n.shopItemAvatarRing,
      'shopItemAvatarGlow' => l10n.shopItemAvatarGlow,
      'shopItemAvatarHalo' => l10n.shopItemAvatarHalo,
      'shopItemNameColorPack' => l10n.shopItemNameColorPack,
      _ => item.id,
    };

class _BalanceHeader extends StatelessWidget {
  const _BalanceHeader({required this.ember});

  final int ember;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ReachlyColors.surface,
        borderRadius: BorderRadius.circular(ReachlyRadius.lg),
        border: Border.all(color: ReachlyColors.stroke),
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.local_fire_department,
              size: 18, color: ReachlyColors.amber),
          const SizedBox(width: 8),
          Text(
            '$ember',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ReachlyColors.ink,
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'Ember',
            style: TextStyle(fontSize: 13, color: ReachlyColors.inkSecondary),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ReachlyColors.inkTertiary,
        ),
      ),
    );
  }
}

class _SlotGrid extends StatelessWidget {
  const _SlotGrid({
    required this.data,
    required this.slot,
    required this.items,
  });

  final ReachlyData data;
  final ShopSlot slot;
  final List<ShopItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.15,
      ),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int i) {
        final ShopItem item = items[i];
        return _ItemTile(
          item: item,
          owned: data.ownedItems.contains(item.id),
          equipped: data.equipped[shopSlotKey(item.slot)] == item.id,
          locked: data.level < item.minLevel,
        );
      },
    );
  }
}

class _ItemTile extends ConsumerWidget {
  const _ItemTile({
    required this.item,
    required this.owned,
    required this.equipped,
    required this.locked,
  });

  final ShopItem item;
  final bool owned;
  final bool equipped;
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppL10n l10n = AppL10n.of(context);
    return GestureDetector(
      onTap: () => _openSheet(context, ref),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: ReachlyColors.surface,
          borderRadius: BorderRadius.circular(ReachlyRadius.lg),
          border: Border.all(
            color: equipped ? ReachlyColors.primary : ReachlyColors.stroke,
            width: equipped ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: item.gradient,
                  borderRadius: BorderRadius.circular(ReachlyRadius.md),
                ),
                child: locked
                    ? const Center(
                        child: Icon(Icons.lock_outline_rounded,
                            size: 18, color: Colors.white70),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              shopItemName(l10n, item),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ReachlyColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              equipped
                  ? l10n.shopEquipped
                  : owned
                      ? l10n.shopOwned
                      : locked
                          ? l10n.shopLevelLocked(item.minLevel)
                          : '${item.price} Ember',
              style: TextStyle(
                fontSize: 12,
                fontWeight: owned || equipped ? FontWeight.w600 : FontWeight.w400,
                color: equipped
                    ? ReachlyColors.primary
                    : owned
                        ? ReachlyColors.inkSecondary
                        : locked
                            ? ReachlyColors.inkTertiary
                            : ReachlyColors.amber,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context, WidgetRef ref) async {
    final AppL10n l10n = AppL10n.of(context);
    final int balance = ref.read(dataProvider).requireValue.stats.emberBalance;
    final int level = ref.read(dataProvider).requireValue.level;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: ReachlyColors.surface,
      builder: (BuildContext sheetContext) {
        final int shortfall = item.price - balance;
        final bool canBuy = !owned && !locked && shortfall <= 0;
        String action;
        if (equipped) {
          action = l10n.shopEquipped;
        } else if (owned) {
          action = l10n.shopEquip;
        } else if (locked) {
          action = l10n.shopLevelLocked(item.minLevel);
        } else if (shortfall > 0) {
          action = l10n.shopShortfall(shortfall);
        } else {
          action = '${l10n.shopBuy} · ${item.price}';
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  height: 120,
                  decoration: BoxDecoration(
                    gradient: item.gradient,
                    borderRadius: BorderRadius.circular(ReachlyRadius.lg),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  shopItemName(l10n, item),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.price} Ember · Lv${item.minLevel}+',
                  style: const TextStyle(
                    fontSize: 13,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: action,
                    height: 48,
                    onPressed: canBuy || (owned && !equipped)
                        ? () async {
                            if (owned) {
                              await ref
                                  .read(dataProvider.notifier)
                                  .equipShopItem(item.id);
                            } else {
                              final PurchaseOutcome outcome = await ref
                                  .read(dataProvider.notifier)
                                  .buyShopItem(item.id);
                              if (outcome != PurchaseOutcome.success) return;
                            }
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          }
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    level >= item.minLevel
                        ? '${l10n.rewardBalance}: $balance'
                        : l10n.shopLevelLocked(item.minLevel),
                    style: const TextStyle(
                      fontSize: 12,
                      color: ReachlyColors.inkTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
