import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';

/// 帮助与支持（p65）。
///
/// 每个话题都是**可展开的**（点一下展开答案）而不是跳去另一个页面。
/// 之前这些行有 `chevron_right` 但没有任何 `onTap` —— 视觉上承诺可点、
/// 实际点了没反应，比不放箭头更糟。其中「Privacy & data」直接跳设置里的
/// 隐私页：那里是同一份内容的权威版本，没必要在帮助页重抄一遍，
/// 抄两份必然出现一处改了一处没改。
class SupportPage extends StatefulWidget {
  const SupportPage({super.key});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  /// 展开的话题下标；-1 表示全部收起。
  int _expanded = -1;

  List<_Topic> _topicsOf(AppL10n l10n) => <_Topic>[
    _Topic(
      icon: Icons.help_outline_rounded,
      label: l10n.supportQuestsTitle,
      subtitle: l10n.supportQuestsSub,
      answer: l10n.supportQuestsBody,
      route: '',
    ),
    _Topic(
      icon: Icons.shield_outlined,
      label: l10n.supportSafetyTitle,
      subtitle: l10n.supportSafetySub,
      answer: l10n.supportSafetyBody,
      route: '',
    ),
    _Topic(
      icon: Icons.lock_outline_rounded,
      label: l10n.supportPrivacyTitle,
      subtitle: l10n.supportPrivacySub,
      answer: '',
      // 隐私说明的权威版本在 `/settings/privacy`，这里直接跳过去。
      route: '/settings/privacy',
    ),
    _Topic(
      icon: Icons.emoji_events_outlined,
      label: l10n.supportBadgesTitle,
      subtitle: l10n.supportBadgesSub,
      answer: l10n.supportBadgesBody,
      route: '',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final List<_Topic> topics = _topicsOf(l10n);
    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              ReachlySpacing.page, 12, ReachlySpacing.page, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: AppL10n.of(context).commonBack,
                    onTap: () => context.pop(),
                  ),
                  SizedBox(width: 12),
                  Text(
                    AppL10n.of(context).settingsHelp,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: ReachlyColors.ink,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 24),
              SectionLabel(AppL10n.of(context).supportCommon),
              SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.zero,
                radius: ReachlyRadius.lg,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < topics.length; i++) ...<Widget>[
                      _TopicRow(
                        topic: topics[i],
                        expanded: _expanded == i,
                        onTap: () => _onTopicTap(i),
                      ),
                      if (i < topics.length - 1)
                        Divider(height: 1, color: ReachlyColors.stroke),
                    ],
                  ],
                ),
              ),
              SizedBox(height: 24),
              SectionLabel(AppL10n.of(context).supportStillStuck),
              SizedBox(height: 12),
              ReachlyCard(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      AppL10n.of(context).supportEmailUs,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: ReachlyColors.ink,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'support@reachly.app',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ReachlyColors.primary,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      AppL10n.of(context).supportEmailBody,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: ReachlyColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20),
              Center(
                child: Text(
                  AppL10n.of(context).settingsVersion,
                  style: TextStyle(
                    fontSize: 12,
                    color: ReachlyColors.inkTertiary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  /// 有独立页面的跳过去，其余就地展开。
  void _onTopicTap(int index) {
    final String route = _topicsOf(AppL10n.of(context))[index].route;
    if (route.isNotEmpty) {
      context.push(route);
      return;
    }
    setState(() => _expanded = _expanded == index ? -1 : index);
  }
}

class _Topic {
  _Topic({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.answer,
    required this.route,
  });

  final IconData icon;
  final String label;
  final String subtitle;

  /// 就地展开的答案；跳转型话题这里是空串。
  final String answer;

  /// 非空表示这个话题有专门的页面，点击跳转而不是展开。
  final String route;
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.topic,
    required this.expanded,
    required this.onTap,
  });

  final _Topic topic;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isLink = topic.route.isNotEmpty;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: ReachlyColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(topic.icon,
                      size: 17, color: ReachlyColors.primary),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        topic.label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: ReachlyColors.ink,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        topic.subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: ReachlyColors.inkTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  isLink
                      ? Icons.chevron_right_rounded
                      : (expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded),
                  size: 18,
                  color: ReachlyColors.inkTertiary,
                ),
              ],
            ),
            if (expanded && topic.answer.isNotEmpty) ...<Widget>[
              SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Text(
                  topic.answer,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.55,
                    color: ReachlyColors.inkSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
