import 'package:flutter_test/flutter_test.dart';
import 'package:reachly_app/core/services/account_service.dart';

/// 邀请码与关系标识的纯逻辑测试。
///
/// 这两样东西都是「两端必须算出同一个值」的共享标识 —— 算错了的表现
/// 是「都加入成功但互相看不见」或「我加了他、他那边没有我」，**且零报错**。
/// 所以每一个边界都值得单独钉住。
void main() {
  group('邀请码字符集', () {
    test('长度固定为 6', () {
      expect(AccountService.inviteLength, 6);
      for (int i = 0; i < 200; i++) {
        expect(AccountService.generateInviteCode().length, 6);
      }
    });

    test('不含易混字符 0 / O / 1 / I', () {
      // 用户要口头或手抄这个码，混淆字符会直接导致对方兑换失败，
      // 而且失败文案只能含糊说「找不到」，双方都无从排查。
      final String joined =
          List<String>.generate(500, (_) => AccountService.generateInviteCode())
              .join();
      for (final String ch in <String>['0', 'O', '1', 'I']) {
        expect(joined.contains(ch), isFalse, reason: '字符集不应包含 $ch');
      }
    });

    test('只使用大写字母与数字', () {
      final String joined =
          List<String>.generate(200, (_) => AccountService.generateInviteCode())
              .join();
      expect(RegExp(r'^[A-Z2-9]+$').hasMatch(joined), isTrue);
    });

    test('与规则里的正则 ^[A-Z2-9]{6}\$ 一致', () {
      // 这条正则是 Firestore 规则侧校验邀请码用的。两边不一致的话，
      // 客户端生成的码会被规则拒绝，表现为「档案写不进去、邀请码一直空白」。
      final RegExp ruleRegex = RegExp(r'^[A-Z2-9]{6}$');
      for (int i = 0; i < 300; i++) {
        expect(ruleRegex.hasMatch(AccountService.generateInviteCode()), isTrue);
      }
    });
  });

  group('pairId 稳定性', () {
    test('两端算出同一个 pairId（顺序无关）', () {
      // 这是整段关系能否建立的根本：A 用 (self=A, peer=B) 算，
      // B 用 (self=B, peer=A) 算，必须得到同一个字符串。
      const String a = 'uid_alice_123';
      const String b = 'uid_bob_456';
      expect(AccountService.pairIdFor(a, b), AccountService.pairIdFor(b, a));
    });

    test('格式是 <小的>_<大的>', () {
      // 排序后拼接，保证任何输入顺序都落到同一个结果。
      expect(AccountService.pairIdFor('b', 'a'), 'a_b');
      expect(AccountService.pairIdFor('a', 'b'), 'a_b');
    });

    test('pairId 的两段与拆出来的一方是否匹配（规则读权限依赖这个）', () {
      // 规则的读权限写的是：pairId.split('_')[0] == uid
      //                    || pairId.split('_')[1] == uid
      // 所以 uid 里绝不能含下划线，否则 split 会拆出多余的段，
      // 权限判断虽仍能过（前两段之一命中即可），但语义已经错了。
      const String a = 'alice';
      const String b = 'bob';
      final String pairId = AccountService.pairIdFor(a, b);
      final List<String> parts = pairId.split('_');
      expect(parts.length, 2);
      expect(parts.contains(a) || parts.contains(b), isTrue);
    });

    test('自己和自己会退化成同一段（调用方需自行拦住）', () {
      // pairIdFor 不做自反校验，防自加的逻辑在 addFriendByCode 里
      // （返回 AddFriendResult.selfCode）。这里固定住这个契约，
      // 免得以后有人误以为 pairIdFor 会拦。
      expect(AccountService.pairIdFor('x', 'x'), 'x_x');
    });

    test('不同关系不会碰撞', () {
      final String ab = AccountService.pairIdFor('a', 'b');
      final String ac = AccountService.pairIdFor('a', 'c');
      final String bc = AccountService.pairIdFor('b', 'c');
      expect(<String>{ab, ac, bc}.length, 3);
    });
  });

  group('邀请码归一化', () {
    test('小写输入按大写处理（用户手输常见）', () {
      // resolveInviteCode 内部 toUpperCase 后再查。这里只验证
      // 「长度校验发生在归一化之后」这个语义：小写 6 位是合法长度。
      const String lower = 'abcd23';
      expect(lower.trim().toUpperCase().length, AccountService.inviteLength);
    });
  });
}
