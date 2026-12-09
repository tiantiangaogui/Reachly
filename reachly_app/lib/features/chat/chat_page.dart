import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../app/route_params.dart';
import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../core/models/friend.dart';
import '../../core/models/local_chat.dart';
import '../../core/providers/reachly_providers.dart';
import '../../l10n/app_localizations.dart';
import 'chat_controller.dart';

/// 1v1 私聊（1.2.0 设计稿 05）。
///
/// 入口只有「人」：用户列表卡片的消息按钮、用户个人页的 Message 按钮。
/// 1.2.0 不做会话列表，所以这一页必须自己把对方是谁讲清楚 —— 头像是、
/// 在线状态、以及一键回到通话。
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({
    super.key,
    required this.friendId,
    this.knownName = '',
    this.knownAvatar = '',
  });

  final String friendId;

  /// 对方不是好友时由路由带上来的资料（见 `Friend.guest`）。
  final String knownName;
  final String knownAvatar;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final String text = _input.text;
    if (text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    _input.clear();
    await ref.read(chatThreadProvider(widget.friendId).notifier).sendText(text);
    if (!mounted) return;
    setState(() => _sending = false);
    _scrollToBottom();
  }

  Future<void> _pickImage() async {
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 70,
    );
    if (file == null) return;
    final Uint8List bytes = await file.readAsBytes();
    final String mime = file.mimeType ?? 'image/jpeg';
    await ref
        .read(chatThreadProvider(widget.friendId).notifier)
        .sendImage('data:$mime;base64,${base64Encode(bytes)}');
    if (!mounted) return;
    _scrollToBottom();
  }

  void _openMenu(Friend friend) {
    final AppL10n l10n = AppL10n.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ReachlyColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ReachlyRadius.xl),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.flag_outlined, size: 20),
              title: Text(l10n.friendReport),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.push(
                  AppRoutes.report(id: friend.id, name: friend.name),
                );
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                size: 20,
                color: ReachlyColors.danger,
              ),
              title: Text(
                l10n.chatClear,
                style: const TextStyle(color: ReachlyColors.danger),
              ),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await ref
                    .read(chatThreadProvider(widget.friendId).notifier)
                    .clear();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final AsyncValue<ReachlyData> dataAsync = ref.watch(dataProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: dataAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: ReachlyColors.primary),
          ),
          error: (_, _) => EmptyState(
            icon: Icons.cloud_off_rounded,
            title: l10n.friendLoadError,
            subtitle: l10n.commonTryAgain,
          ),
          data: (data) {
            final Friend? known = data.friendById(widget.friendId);
            if (known == null && widget.friendId.isEmpty) {
              return EmptyState(
                icon: Icons.person_off_outlined,
                title: l10n.friendGoneTitle,
                subtitle: l10n.friendMaybeRemoved,
              );
            }
            // 非好友也能聊：名字头像从路由来，关系区块本来就不在这一页。
            final Friend friend =
                known ??
                Friend.guest(
                  id: widget.friendId,
                  name: widget.knownName.isEmpty
                      ? widget.friendId
                      : widget.knownName,
                  avatarUrl: widget.knownAvatar,
                );

            final AsyncValue<List<LocalChat>> thread = ref.watch(
              chatThreadProvider(widget.friendId),
            );

            return Column(
              children: [
                _ChatHeader(
                  friend: friend,
                  onBack: () => context.pop(),
                  // 通话不看好友关系与在线状态，点了就拨。
                  onCall: () => context.push(
                    AppRoutes.callSetup(
                      'friend:${friend.id}',
                      name: friend.name,
                      avatar: friend.avatarUrl,
                    ),
                  ),
                  onMenu: () => _openMenu(friend),
                ),
                Expanded(
                  // 点空白处收起键盘：聊天页最常见的操作就是「看完消息想关键盘」，
                  // 只靠拖动列表收起的话，短会话（没有可滚内容）根本拖不动。
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => FocusScope.of(context).unfocus(),
                    child: thread.when(
                      loading: () => const SizedBox.shrink(),
                      error: (_, _) => EmptyState(
                        icon: Icons.chat_rounded,
                        title: l10n.chatEmptyTitle,
                        subtitle: l10n.chatEmptySub,
                      ),
                      data: (messages) {
                        if (messages.isEmpty) {
                          return EmptyState(
                            icon: Icons.chat_rounded,
                            title: l10n.chatEmptyTitle,
                            subtitle: l10n.chatEmptySub,
                          );
                        }
                        _scrollToBottom();
                        return ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: messages.length,
                          itemBuilder: (context, i) {
                            final LocalChat m = messages[i];
                            final bool newDay =
                                i == 0 ||
                                !_sameDay(messages[i - 1].sentAt, m.sentAt);
                            return Column(
                              // stretch 是必须的：默认 center 会让整个气泡块
                              // 按内容宽度居中，自己发的消息就贴不到右边。
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (newDay) _DayDivider(date: m.sentAt),
                                _Bubble(message: m),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
                _InputBar(
                  controller: _input,
                  hint: l10n.chatInputHint,
                  sendLabel: l10n.actionMessage,
                  onSend: _send,
                  onPickImage: _pickImage,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _ChatHeader extends StatelessWidget {
  const _ChatHeader({
    required this.friend,
    required this.onBack,
    required this.onCall,
    required this.onMenu,
  });

  final Friend friend;
  final VoidCallback onBack;
  final VoidCallback? onCall;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final bool online = friend.isAvailableNow(DateTime.now());

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 10),
      decoration: const BoxDecoration(
        color: ReachlyColors.background,
        border: Border(bottom: BorderSide(color: ReachlyColors.stroke)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            color: ReachlyColors.ink,
            tooltip: l10n.commonBack,
          ),
          ReachlyAvatar(
            url: friend.avatarUrl,
            size: 36,
            statusColor: online ? ReachlyColors.secondary : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ReachlyColors.ink,
                  ),
                ),
                Text(
                  friend.statusLabelOf(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: online
                        ? ReachlyColors.secondary
                        : ReachlyColors.inkTertiary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onCall,
            icon: const Icon(Icons.videocam_rounded, size: 22),
            color: onCall == null
                ? ReachlyColors.inkTertiary
                : ReachlyColors.primary,
            tooltip: l10n.actionCall,
          ),
          IconButton(
            onPressed: onMenu,
            icon: const Icon(Icons.more_horiz_rounded, size: 22),
            color: ReachlyColors.ink,
          ),
        ],
      ),
    );
  }
}

class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final AppL10n l10n = AppL10n.of(context);
    final DateTime now = DateTime.now();
    final bool today =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final String label = today
        ? l10n.chatDateToday
        : DateFormat.MMMd(
            Localizations.localeOf(context).toString(),
          ).format(date);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: ReachlyColors.surfaceAlt,
            borderRadius: BorderRadius.circular(ReachlyRadius.full),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: ReachlyColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final LocalChat message;

  @override
  Widget build(BuildContext context) {
    final bool mine = message.mine;
    final BorderRadius radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(mine ? 18 : 6),
      bottomRight: Radius.circular(mine ? 6 : 18),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.74,
            ),
            child: Container(
              padding: message.kind == LocalChatKind.image
                  ? const EdgeInsets.all(4)
                  : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: mine ? ReachlyColors.primary : ReachlyColors.surface,
                borderRadius: radius,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A2B2622),
                    offset: Offset(0, 2),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: message.kind == LocalChatKind.image
                  ? _ImageContent(dataUri: message.text)
                  : Text(
                      message.text,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.35,
                        color: mine ? Colors.white : ReachlyColors.ink,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            DateFormat.Hm(
              Localizations.localeOf(context).toString(),
            ).format(message.sentAt),
            style: const TextStyle(
              fontSize: 10,
              color: ReachlyColors.inkTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageContent extends StatelessWidget {
  const _ImageContent({required this.dataUri});

  final String dataUri;

  @override
  Widget build(BuildContext context) {
    final int comma = dataUri.indexOf(',');
    if (!dataUri.startsWith('data:') || comma < 0) {
      return const SizedBox.shrink();
    }
    Uint8List bytes;
    try {
      bytes = base64Decode(dataUri.substring(comma + 1));
    } on FormatException {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.memory(
        bytes,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.hint,
    required this.sendLabel,
    required this.onSend,
    required this.onPickImage,
  });

  final TextEditingController controller;
  final String hint;
  final String sendLabel;
  final VoidCallback onSend;
  final VoidCallback onPickImage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: const BoxDecoration(
        color: ReachlyColors.surface,
        border: Border(top: BorderSide(color: ReachlyColors.stroke)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: Material(
              color: ReachlyColors.surfaceAlt,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPickImage,
                child: const Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: ReachlyColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 120),
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                style: const TextStyle(fontSize: 15, color: ReachlyColors.ink),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: ReachlyColors.background,
                  hintText: hint,
                  hintStyle: const TextStyle(
                    fontSize: 15,
                    color: ReachlyColors.inkTertiary,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: sendLabel,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Material(
                color: ReachlyColors.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onSend,
                  child: const Icon(
                    Icons.arrow_upward_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
