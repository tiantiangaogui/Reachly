/// 对外展示的用户 ID。
///
/// 规则（产品确认）：
///   - 女性 `L` + 7 位数字，男性 `M` + 7 位数字，例：`L0482913`
///   - 注册时生成一次，之后**不可修改**
///   - 唯一
///
/// ## 为什么不用 Firebase uid
///
/// uid 是内部主键：28 位随机串，用户念不出来、也记不住；而且它直接暴露
/// 「平台一共有多少个账号」这类信息。对外交流（加好友、报号码）需要一个
/// 短、好念、能一眼看出性别位的号码，这就是这个 ID 存在的理由。
///
/// ## 唯一性怎么保证
///
/// 本地生成 + 云端档案落库。真正的强唯一需要服务端唯一索引
/// （`public_ids/{id}` 的 create-only 规则），这一条在技术侧待办里 ——
/// 见 `docs/1.2.0_开发计划.md` §10。当前实现下，同一账号的 ID 只会生成一次
/// （幂等），跨账号撞号概率是 1/10,000,000 × 同性别用户数。
library;

import 'dart:math';

class PublicId {
  const PublicId._();

  static const String prefixFemale = 'L';
  static const String prefixMale = 'M';

  static const String genderFemale = 'female';
  static const String genderMale = 'male';

  /// 数字位数（固定补零到 7 位，保证长度一致、便于朗读）。
  static const int digits = 7;

  /// 生成一个新 ID。
  ///
  /// [random] 只给测试注入固定种子用，生产走 [Random.secure]。
  static String generate(String gender, {Random? random}) {
    final Random r = random ?? Random.secure();
    final int n = r.nextInt(10000000);
    final String prefix =
        gender == genderMale ? prefixMale : prefixFemale;
    return '$prefix${n.toString().padLeft(digits, '0')}';
  }

  /// 合法格式：`L` 或 `M` 开头，后接 1–7 位数字。
  static bool isValid(String value) =>
      RegExp(r'^[LM]\d{1,7}$').hasMatch(value);

  /// 性别是否合法（只接受这两个值，避免出现 `L` 前缀配 `male` 的组合）。
  static bool isValidGender(String gender) =>
      gender == genderFemale || gender == genderMale;
}
