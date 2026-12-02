/// 活跃档位：用户在设置里勾选的「通常什么时候能接电话」。
///
/// ## 为什么需要它
///
/// 好友列表里原来那句「Available 7–9pm」是**写死的** ——
/// `Friend.statusLabel` 在 `availableHint` 为空时直接返回这个常量，
/// 而 `availableHint` 从来没有任何地方写过。于是每个人、任何时候看到的
/// 都是同一句话，等于没有信息。更糟的是它看起来像真实数据，
/// 用户会据此判断「现在能不能打」，然后打不通。
///
/// ## 数据怎么流
///
/// 它是**对方声明的**，所以要跟着关系文档走，和 `names` / `avatars`
/// 同一处、同一套「两端各写自己那一份」的约定：
///
/// ```
/// 我在设置里勾选 → 写 friendships/{pairId}.availability[我] = "evenings,weekends"
/// 好友拉取好友列表 → 读 availability[对方] → Friend.activeSlots
/// ```
///
/// `users/{uid}` 是仅本人可读的，好友拿不到，所以只能走共享的关系文档。
library;

import '../../l10n/app_localizations.dart';

class ActiveSlots {
  const ActiveSlots._();

  /// 全部档位。顺序即设置页的展示顺序。
  static const List<String> all = <String>[
    'mornings',
    'afternoons',
    'evenings',
    'lateNights',
    'weekends',
  ];

  /// 档位 → 名称（用在「Usually evenings」这类句子里，以及设置页的行标题）。
  ///
  /// 这里只留英文兜底：真正的展示文案在 `slotNameOf` 里按语言取。
  static const Map<String, String> labels = <String, String>{
    'mornings': 'mornings',
    'afternoons': 'afternoons',
    'evenings': 'evenings',
    'lateNights': 'late nights',
    'weekends': 'weekends',
  };

  /// 档位 → 设置页里的一句说明（含具体时段，让用户知道自己在声明什么）。
  ///
  /// 同上，英文兜底；展示走 `slotHintOf`。
  static const Map<String, String> hints = <String, String>{
    'mornings': '6am – 12pm',
    'afternoons': '12pm – 5pm',
    'evenings': '5pm – 10pm',
    'lateNights': '10pm – 2am',
    'weekends': 'All day, Saturday and Sunday',
  };

  /// 每个档位覆盖的小时区间（左闭右开）。`weekends` 不看小时、只看星期，
  /// 所以不在这里 —— 把它塞成一个区间一定错，周末是一整天。
  static const Map<String, (int, int)> _ranges = <String, (int, int)>{
    'mornings': (6, 12),
    'afternoons': (12, 17),
    'evenings': (17, 22),
    'lateNights': (22, 26), // 22:00 – 02:00，跨夜用 >24 表示，避免绕回判断
  };

  /// 解析存储 / 云端传来的字符串。无法识别的档位直接丢掉。
  ///
  /// 丢掉而不是报错：档位集合将来会加减，而字符串可能来自旧版本客户端
  /// 或对方设备。一个陌生词不该让整条好友记录解析失败 ——
  /// 那会让对方整个人从列表里消失（比少一个档位严重得多）。
  static List<String> parse(String raw) {
    if (raw.isEmpty) return const <String>[];
    final Set<String> known = all.toSet();
    final List<String> out = <String>[];
    for (final String part in raw.split(',')) {
      final String key = part.trim();
      if (key.isEmpty || !known.contains(key) || out.contains(key)) continue;
      out.add(key);
    }
    // 按 all 的顺序排，保证「我勾的顺序」不影响展示与比较。
    out.sort((String a, String b) => all.indexOf(a).compareTo(all.indexOf(b)));
    return out;
  }

  /// 序列化成存储 / 云端用的字符串。
  static String encode(List<String> slots) {
    final List<String> ordered = <String>[...slots]
      ..sort((String a, String b) => all.indexOf(a).compareTo(all.indexOf(b)));
    return ordered.join(',');
  }

  /// 当前时刻是否落在任一档位内。
  ///
  /// `weekends` 单独判星期；其余按小时判。跨夜的 `lateNights` 用
  /// 「22:00 到次日 02:00」表达 —— 实现上把凌晨 0–2 点折算成 24–26 点，
  /// 就不用写两段区间。
  static bool isNow(List<String> slots, DateTime now) {
    if (slots.isEmpty) return false;
    final bool weekend =
        now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;
    if (weekend && slots.contains('weekends')) return true;

    // 0–2 点同时可能属于 lateNights（22–26）。hour 折算成 24/25，
    // 这样 1 点既落在 lateNights 的 (22,26) 里，也不会误判成 mornings。
    final int hour = now.hour;
    final int folded = hour < 2 ? hour + 24 : hour;
    for (final String slot in slots) {
      final (int start, int end)? range = _ranges[slot];
      if (range == null) continue; // weekends
      if (folded >= range.$1 && folded < range.$2) return true;
    }
    return false;
  }

  /// 「Usually evenings」里的那半句（档位**名称**，不是时间区间）。
  static String summaryOf(AppL10n l10n, List<String> slots) {
    final List<String> names = slots
        .map((String s) => slotNameOf(l10n, s, labels[s] ?? s))
        .toList(growable: false);
    if (names.isEmpty) return '';
    if (names.length == 1) return names.first;
    return '${names.sublist(0, names.length - 1).join(', ')} & ${names.last}';
  }
}


/// 时段**名称**（用于「通常 evenings」这类句子）。
///
/// 与 [slotHintOf] 分开：名称是名词短语，说明是「具体几点到几点」。
/// 两者混用会让设置页的行标题变成一串时间（早先就是这样，标题和副标题
/// 都显示 6am–12pm，看起来像重复）。
String slotNameOf(AppL10n l10n, String id, String fallback) => switch (id) {
      'mornings' => l10n.slotNameMornings,
      'afternoons' => l10n.slotNameAfternoons,
      'evenings' => l10n.slotNameEvenings,
      'lateNights' => l10n.slotNameLateNights,
      'weekends' => l10n.slotNameWeekends,
      _ => fallback,
    };

/// 时段**区间说明**（设置页行标题下面那行灰字）。
String slotHintOf(AppL10n l10n, String id, String fallback) => switch (id) {
      'mornings' => l10n.slotMornings,
      'afternoons' => l10n.slotAfternoons,
      'evenings' => l10n.slotEvenings,
      'lateNights' => l10n.slotLateNights,
      'weekends' => l10n.slotWeekends,
      _ => fallback,
    };
