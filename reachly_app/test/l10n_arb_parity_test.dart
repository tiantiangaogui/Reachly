import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ARB 文件之间的契约。
///
/// 上一轮加语种时漏过一条文案 —— 编译不报错、界面也不空白（gen_l10n 会
/// 静默回落到英文模板），只有真机上翻到那一页、发现整屏中文里夹一句英文
/// 才会发现。这种问题靠人眼回归不可靠，所以在这里卡死。
///
/// 三条断言：
///   1. 键集合与 `app_en.arb` 完全一致（不多不少）；
///   2. 占位符（`{n}` / `{name}`…）与英文模板逐个对齐 —— 少一个就是
///      `Missing placeholder` 运行时异常，多一个则永远填不进去；
///   3. 没有空字符串（空值在界面上表现为「文字消失」，比英文更糟）。
void main() {
  final Directory dir = Directory('lib/l10n');
  final File template = File('${dir.path}/app_en.arb');

  late Map<String, dynamic> en;
  late List<String> enKeys;

  setUpAll(() {
    en = jsonDecode(template.readAsStringSync()) as Map<String, dynamic>;
    enKeys = en.keys.where((String k) => !k.startsWith('@')).toList();
  });

  List<File> arbFiles() => dir
      .listSync()
      .whereType<File>()
      .where((File f) => f.path.endsWith('.arb'))
      .toList()
    ..sort((File a, File b) => a.path.compareTo(b.path));

  test('每个 ARB 都与英文模板键集合一致', () {
    final List<String> problems = <String>[];

    for (final File file in arbFiles()) {
      final Map<String, dynamic> data =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final String name = file.uri.pathSegments.last;

      final List<String> missing =
          enKeys.where((String k) => !data.containsKey(k)).toList();
      final List<String> extra = data.keys
          .where((String k) => !k.startsWith('@') && !en.containsKey(k))
          .toList();

      if (missing.isNotEmpty) {
        problems.add('$name 缺少 ${missing.length} 个键：'
            '${missing.take(5).join(', ')}${missing.length > 5 ? ' …' : ''}');
      }
      if (extra.isNotEmpty) {
        problems.add('$name 多出 ${extra.length} 个键：'
            '${extra.take(5).join(', ')}${extra.length > 5 ? ' …' : ''}');
      }
    }

    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('占位符与英文模板逐个一致', () {
    final RegExp placeholder = RegExp(r'\{(\w+)\}');
    final List<String> problems = <String>[];

    for (final File file in arbFiles()) {
      final Map<String, dynamic> data =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final String name = file.uri.pathSegments.last;

      for (final String key in enKeys) {
        final Object? raw = data[key];
        if (raw is! String) continue;
        final Set<String> expected =
            placeholder.allMatches(en[key] as String).map((RegExpMatch m) => m[1]!).toSet();
        final Set<String> actual =
            placeholder.allMatches(raw).map((RegExpMatch m) => m[1]!).toSet();
        if (expected.length != actual.length ||
            !expected.containsAll(actual)) {
          problems.add('$name · $key：期望 $expected，实际 $actual');
        }
      }
    }

    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('没有空文案', () {
    final List<String> problems = <String>[];

    for (final File file in arbFiles()) {
      final Map<String, dynamic> data =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final String name = file.uri.pathSegments.last;
      for (final String key in enKeys) {
        final Object? raw = data[key];
        if (raw is String && raw.trim().isEmpty) problems.add('$name · $key');
      }
    }

    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
