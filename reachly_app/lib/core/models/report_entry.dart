import 'package:flutter/material.dart';

/// 举报原因目录。
///
/// 单独抽出来是因为同一个原因要在两个页面出现：举报页选它、屏蔽列表页显示它。
/// 存进本地的永远是 [ReportReason.code] 而不是文案 —— 文案会改，改一次
/// 老记录就全部对不上了；code 稳定，展示时再映射。
class ReportReason {
  const ReportReason(this.code, this.label, this.icon);

  final String code;
  final String label;
  final IconData icon;

  static const List<ReportReason> all = <ReportReason>[
    ReportReason(
        'harassment', 'Harassment or bullying', Icons.sentiment_very_dissatisfied_rounded),
    ReportReason('inappropriate', 'Inappropriate content', Icons.visibility_off_rounded),
    ReportReason('spam', 'Spam or scam', Icons.report_gmailerrorred_rounded),
    ReportReason('underage', 'Appears to be under 13', Icons.child_care_rounded),
    ReportReason('other', 'Something else', Icons.more_horiz_rounded),
  ];

  /// 找不到时返回空串（老记录或将来删掉某个原因），由调用方决定怎么显示。
  static String labelOf(String code) {
    for (final ReportReason r in all) {
      if (r.code == code) return r.label;
    }
    return '';
  }
}

/// 一条举报记录，兼作屏蔽名单的条目。
///
/// 为什么举报与屏蔽共用一条记录：用户点「提交举报」时勾了「同时拉黑」，
/// 这两个动作本来就是同一件事的两面。分成两份存储会出现
/// 「举报了但名单里没有」「名单里有但找不到举报原因」这类对不上的状态，
/// 而这一版真正生效的动作只有**屏蔽**，举报原因只是挂在它身上的备注。
class ReportEntry {
  const ReportEntry({
    required this.targetId,
    required this.targetName,
    this.reasonCode = '',
    required this.reportedAt,
    this.blocked = false,
  });

  /// 对方 uid。空串表示这次举报只有名字没有 id（例如老链接进来的），
  /// 这种记录**无法参与来电拦截** —— 拦截是按 uid 比对的。
  final String targetId;
  final String targetName;
  final String reasonCode;
  final DateTime reportedAt;

  /// 是否同时屏蔽。未屏蔽的举报记录只用于展示，不影响通话。
  final bool blocked;

  ReportEntry copyWith({
    String? targetName,
    String? reasonCode,
    DateTime? reportedAt,
    bool? blocked,
  }) {
    return ReportEntry(
      targetId: targetId,
      targetName: targetName ?? this.targetName,
      reasonCode: reasonCode ?? this.reasonCode,
      reportedAt: reportedAt ?? this.reportedAt,
      blocked: blocked ?? this.blocked,
    );
  }

  /// 列表页那一行小字：`Harassment or bullying · Aug 14`。
  ///
  /// 没有原因（用户直接拉黑没举报）时只显示日期，不硬凑一个原因出来。
  String get subtitle {
    final String label = ReportReason.labelOf(reasonCode);
    final String date = _shortDate(reportedAt);
    return label.isEmpty ? date : '$label · $date';
  }

  static String _shortDate(DateTime d) {
    const List<String> months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'targetId': targetId,
        'targetName': targetName,
        'reasonCode': reasonCode,
        'reportedAt': reportedAt.millisecondsSinceEpoch,
        'blocked': blocked,
      };

  /// 解析失败返回 null（调用方直接丢掉这一条）。
  ///
  /// `targetName` 缺失时用占位名而不是 null：列表要显示一个人，
  /// 名字没了但记录还在时，显示「Unknown」比整条记录消失更接近事实。
  static ReportEntry? fromJson(Map<String, dynamic> m) {
    final Object? id = m['targetId'];
    if (id is! String || id.isEmpty) return null;
    return ReportEntry(
      targetId: id,
      targetName: (m['targetName'] as String?)?.isNotEmpty == true
          ? m['targetName'] as String
          : 'Unknown',
      reasonCode: m['reasonCode'] as String? ?? '',
      reportedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['reportedAt'] as num?)?.toInt() ?? 0),
      blocked: m['blocked'] as bool? ?? false,
    );
  }
}
