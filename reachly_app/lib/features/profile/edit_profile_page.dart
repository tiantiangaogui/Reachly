import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme/colors.dart';
import '../../app/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import '../../core/providers/reachly_providers.dart';
import '../../core/services/cloudinary_service.dart';

/// 编辑资料（头像 + 昵称）。
///
/// 这两件事放在同一页是有理由的：它们指向同一个动作 ——
/// 「我在别人列表里长什么样」。分两页会让用户为了改个头像和名字
/// 走两遍入口，而且两页都要各自处理一次保存态的 loading / 失败提示。
///
/// ## 为什么是「先改后存」而不是「选完即传」
///
/// 早先做成选中就立刻上传、昵称失焦即保存。实测下来两处都不对：
///   - 用户改完不知道到底存没存 —— 页面上没有任何「已保存」的落点，
///     返回上一页时心里没底（反馈原话：「没有保存按钮」）；
///   - 传图过程里没有可撤销的时机，选错一张就只能再选一张覆盖，
///     而第一张已经在云端留下一个孤儿文件。
///
/// 现在改成：选中的图先留在内存里本地预览，**由 Save 一次性提交**。
/// 这样「保存」是一个明确的动作，按钮的加载态就是「存了没有」的答案。
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  late final TextEditingController _name;
  final ImagePicker _picker = ImagePicker();

  /// 待提交的新头像（已在内存里，还没上传）。
  Uint8List? _pendingBytes;
  String _pendingMime = 'image/jpeg';

  /// 标记「要移除头像」。与 [_pendingBytes] 互斥。
  bool _pendingRemove = false;

  bool _saving = false;

  /// 已提交过的昵称，用来判断有没有实际改动。
  late String _committedName;

  @override
  void initState() {
    super.initState();
    _committedName = ref.read(sessionProvider).displayName.trim();
    _name = TextEditingController(text: _committedName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  // ── 选图 ────────────────────────────────────────────────

  Future<void> _pickAvatar(ImageSource source) async {
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        // ⚠️ 这三个参数在 **Web 上不被支持**（插件文档明说会被静默忽略，
        // 而且会走进它自带的 canvas 缩放器）。Web 端不传，避免多绕一层
        // 我们控制不到的代码 —— 那边由浏览器给原图，体积上限在
        // CloudinaryService 里拦。
        maxWidth: kIsWeb ? null : 1024,
        maxHeight: kIsWeb ? null : 1024,
        imageQuality: kIsWeb ? null : 88,
      );
    } on Object catch (e) {
      // 用户取消选择不该报错；其余失败必须让用户看见。
      // 早先写的是 `on Object { return; }`，把「选择器根本打不开」
      // 也一起吞掉了 —— 表现是点「Choose from library」毫无反应，
      // 排查时看不到任何线索。这个吞异常的写法是那次排查最大的障碍。
      debugPrint('选择图片失败：$e');
      if (mounted) _toast(AppL10n.of(context).editPhotoOpenFailed);
      return;
    }
    if (picked == null) return;

    // 读字节这一步也可能失败（文件被移动、权限被撤）。
    final String mime = picked.mimeType ?? 'image/jpeg';
    Uint8List bytes;
    try {
      bytes = await picked.readAsBytes();
    } on Object catch (e) {
      debugPrint('读取所选图片失败：$e');
      if (mounted) _toast(AppL10n.of(context).editPhotoReadFailed);
      return;
    }
    if (!mounted) return;

    setState(() {
      _pendingBytes = bytes;
      _pendingMime = mime;
      _pendingRemove = false;
    });
  }

  void _removeAvatar() {
    setState(() {
      _pendingBytes = null;
      _pendingRemove = true;
    });
  }

  // ── 保存 ────────────────────────────────────────────────

  /// 一次性提交昵称与头像。
  ///
  /// 两项**独立提交**，任一项失败不回滚另一项 —— 用户改了两样东西，
  /// 其中一样失败就把另一样也丢掉是更糟的结果。失败项在提示里点名。
  Future<void> _save() async {
    if (_saving) return;

    final String trimmed = _name.text.trim();
    final bool nameChanged = trimmed != _committedName;
    final Uint8List? pendingBytes = _pendingBytes;
    final bool avatarChanged = _pendingRemove || pendingBytes != null;

    if (!nameChanged && !avatarChanged) {
      _toast(AppL10n.of(context).editNothingToSave);
      return;
    }
    if (nameChanged && trimmed.isEmpty) {
      _toast(AppL10n.of(context).editNameEmpty);
      return;
    }
    // 体积在客户端先拦一道，理由：服务层把「太大」和「网络失败」都压成
    // 同一个 false，用户只会看到「保存失败，重试」—— 而重试永远不会成功。
    if (pendingBytes != null &&
        pendingBytes.length > CloudinaryService.maxBytes) {
      final int mb = CloudinaryService.maxBytes ~/ (1024 * 1024);
      _toast(AppL10n.of(context).editPhotoTooLarge(mb));
      return;
    }

    setState(() => _saving = true);
    final SessionNotifier session = ref.read(sessionProvider.notifier);
    String? failed;

    if (nameChanged) {
      final bool ok = await session.updateDisplayName(trimmed);
      if (ok) {
        _committedName = trimmed;
      } else {
        failed = 'name';
      }
    }

    if (avatarChanged) {
      final bool ok = _pendingRemove
          ? await session.clearAvatar()
          : await session.updateAvatarUrl(
              // avatarChanged 且不在移除态 ⇒ pendingBytes 一定非空。
              // 空 list 是不可能分支的兜底，会被服务层判为失败。
              pendingBytes ?? Uint8List(0),
              mimeType: _pendingMime,
            );
      if (ok) {
        _pendingRemove = false;
        _pendingBytes = null;
      } else {
        failed = failed == null ? 'photo' : 'both';
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);

    switch (failed) {
      case null:
        _toast(AppL10n.of(context).editSaved);
      case 'name':
        _toast(AppL10n.of(context).editNameSaveFailed);
      case 'photo':
        _toast(AppL10n.of(context).editPhotoSaveFailed);
      default:
        _toast(AppL10n.of(context).editNothingSaved);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: ReachlyColors.ink,
      ),
    );
  }

  // ── UI ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);

    return Scaffold(
      backgroundColor: ReachlyColors.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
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
                          AppL10n.of(context).editProfileTitle,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: ReachlyColors.ink,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 28),
                    Center(child: _avatarPicker(session)),
                    SizedBox(height: 12),
                    Center(
                      child: Text(
                        AppL10n.of(context).editTapPhoto,
                        style: TextStyle(
                          fontSize: 12,
                          color: ReachlyColors.inkTertiary,
                        ),
                      ),
                    ),
                    SizedBox(height: 28),
                    SectionLabel(AppL10n.of(context).editDisplayName),
                    SizedBox(height: 10),
                    _nameField(),
                    SizedBox(height: 8),
                    Text(
                      AppL10n.of(context).editNameCaption,
                      style: TextStyle(
                        fontSize: 12,
                        color: ReachlyColors.inkTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 保存按钮固定在底部，不放进滚动区：页面内容不长，
            // 用户改完头像通常还停在顶部，按钮若跟着内容滚，
            // 就会在需要它的时候不在视野里。
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  ReachlySpacing.page, 8, ReachlySpacing.page, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  // 不做「无改动就置灰」—— 置灰的灰按钮看起来就像
                  // 「按钮不存在」，而这正是这一轮要修掉的问题。
                  // 没改动时点一下会明确告知 Nothing to save yet。
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: ReachlyColors.primary,
                    disabledBackgroundColor: ReachlyColors.stroke,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ReachlyRadius.full),
                    ),
                  ),
                  child: _saving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          AppL10n.of(context).editSave,
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatarPicker(SessionState session) {
    final Uint8List? pending = _pendingBytes;
    final bool showPlaceholder = _pendingRemove && pending == null;

    return SizedBox(
      width: 132,
      height: 132,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          GestureDetector(
            onTap: _saving ? null : _showSourceSheet,
            child: SizedBox(
              width: 124,
              height: 124,
              child: pending != null
                  // 本地预览：选完立刻能看到，但还没上传。
                  ? ClipOval(
                      child: Image.memory(
                        pending,
                        width: 124,
                        height: 124,
                        fit: BoxFit.cover,
                      ),
                    )
                  : ReachlyAvatar(
                      url: showPlaceholder ? '' : session.avatarUrl,
                      size: 124,
                    ),
            ),
          ),
          // 相机角标**始终显示**。
          //
          // 早先写成 `if (canRemove)` —— 也就是没头像时不显示角标，
          // 结果最需要「这里可以点」这个提示的那批用户（还没设过头像的人）
          // 反而看不到任何可点的暗示。
          Positioned(
            right: 0,
            bottom: 0,
            child: GestureDetector(
              onTap: _saving ? null : _showSourceSheet,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: ReachlyColors.primary,
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: ReachlyColors.background, width: 3),
                ),
                child: Icon(Icons.camera_alt_rounded,
                    size: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 选图片来源。
  ///
  /// Web 端没有「相机」，只有文件选择 —— 但 `image_picker_for_web` 对
  /// `ImageSource.camera` 会退化成一个带 `capture` 属性的 file input，
  /// 在桌面浏览器上表现和相册一样。所以两端都给出两个选项，
  /// 不做平台分支：多一个选项不会让人困惑，少一个却会让人以为功能缺失。
  void _showSourceSheet() {
    final bool hasPending = _pendingBytes != null;
    final bool hasRemote = ref.read(sessionProvider).avatarUrl.isNotEmpty;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ReachlyColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ReachlyRadius.lg),
        ),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: ReachlyColors.stroke,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.photo_library_outlined,
                    color: ReachlyColors.inkSecondary),
                title: Text(AppL10n.of(context).editChooseLibrary),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickAvatar(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined,
                    color: ReachlyColors.inkSecondary),
                title: Text(AppL10n.of(context).editTakePhoto),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _pickAvatar(ImageSource.camera);
                },
              ),
              if (hasRemote || hasPending)
                ListTile(
                  leading: Icon(Icons.delete_outline_rounded,
                      color: ReachlyColors.danger),
                  title: Text(
                    AppL10n.of(context).editRemovePhoto,
                    style: TextStyle(color: ReachlyColors.danger),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _removeAvatar();
                  },
                ),
              SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _nameField() {
    return ReachlyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: TextField(
        controller: _name,
        enabled: !_saving,
        textInputAction: TextInputAction.done,
        maxLength: 24,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ReachlyColors.ink,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          counterText: '',
          hintText: AppL10n.of(context).editNameHint,
          hintStyle: TextStyle(
            fontSize: 16,
            color: ReachlyColors.inkTertiary,
          ),
        ),
        // onChanged 只用来让 _hasChanges 参与构建；提交统一走 Save。
        // 改一个字就触发一次云端写入，会让用户完全失去
        // 「我到底改了什么、存了没有」的控制感。
        onChanged: (_) => setState(() {}),
      ),
    );
  }
}
