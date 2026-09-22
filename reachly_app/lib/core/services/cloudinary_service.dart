import 'dart:convert';

import 'package:http/http.dart' as http;

/// 头像上传到 Cloudinary。
///
/// ## 为什么是无签名直传
///
/// Cloudinary 的签名上传需要 **API Secret** —— 那把密钥能改、能删整个账号下
/// 的资源，放进客户端包体等于公开。所以客户端只能用**无签名 preset**
/// （`upload_preset`），此时请求里只有 cloud name 和 preset 名，两者都是
/// 设计成公开的信息。真正的限制（允许哪些格式、体积上限、落到哪个目录）
/// 由服务端 preset 配置决定，不在客户端。
///
/// ## 为什么不留本地文件，只留 URL
///
/// 图片进 Cloudinary 之后我们只需要那个 https 地址。头像地址是**跨设备**
/// 要用的东西 —— 存在本地 SharedPreferences 里的只有一份缓存
/// （[ReachlyStore.avatarUrl]），权威副本在 `users/{uid}`。
class CloudinaryService {
  CloudinaryService({http.Client? client}) : _client = client ?? http.Client();

  static const String _cloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD',
    defaultValue: 'abryxtbg',
  );

  static const String _uploadPreset = String.fromEnvironment(
    'CLOUDINARY_PRESET',
    defaultValue: 'ml_default',
  );

  /// 头像统一落在 `reachly/avatars/` 下，与同账号下其他应用的数据分开，
  /// 且便于日后在控制台按目录清理。
  static const String _folder = String.fromEnvironment(
    'CLOUDINARY_FOLDER',
    defaultValue: 'reachly/avatars',
  );

  /// 头像体积上限（字节）。
  ///
  /// 比移动端惯用的 5MB 放宽到 10MB：Web 端**拿不到插件的缩放能力**
  /// （`maxWidth`/`maxHeight`/`imageQuality` 在 web 上被静默忽略），
  /// 手机拍的原图直接就是 3–8MB。卡在 5MB 会让相当一部分正常照片
  /// 被判「太大」。Cloudinary 免费档单文件上限 10MB，取它的上限。
  ///
  /// 无签名 preset 侧也会再卡一次，但那是服务端配置；客户端先拦一道
  /// 能让用户拿到「这张图太大了」而不是一个静默失败。
  static const int maxBytes = 10 * 1024 * 1024;

  final http.Client _client;

  /// 配置齐全（cloud name + preset 都非空）时才允许上传。
  bool get isConfigured => _cloudName.isNotEmpty && _uploadPreset.isNotEmpty;

  Uri get _uploadUri =>
      Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');

  /// 上传一张头像，成功返回 https 地址，失败返回 null。
  ///
  /// ## ⚠️ [publicId] 必须**每次都不一样** —— 这是本服务最容易写错的地方
  ///
  /// 实测（`_verify/probe_publicid_collision.py`，同一 preset 连传两张完全
  /// 不同的图）：**`public_id` 已存在时，Cloudinary 不覆盖、不报错，
  /// 而是直接返回那个已存在的资源** —— HTTP 200，`version` 不变，
  /// `width`/`height`/`bytes` 全是旧图的，`secure_url` 也是旧 URL。
  ///
  /// 后果按严重程度排：
  ///   1. **上传静默变成空操作**。用户换了照片，拿回来的还是上一个 URL，
  ///      界面显示旧图（实测表现：任何图传上去都变成最初那张）——
  ///      而全过程没有任何错误。
  ///   2. **所有人共用一张头像**。早先的实现把 `filename` 写死成 `'avatar.jpg'`，
  ///      而 Cloudinary 在没给 `public_id` 时**用文件名当 public_id**，
  ///      于是全部用户都落在 `reachly/avatars/avatar` 上 ——
  ///      B 解析到的头像地址其实是 A 的照片。这是隐私问题，不只是显示问题。
  ///   3. **浏览器还会缓存**。URL 不变 ⇒ 即便云端真换了，前端也拿不到新的。
  ///
  /// 所以调用方必须传一个**唯一**的 [publicId]（约定 `<uid>_<毫秒时间戳>`）：
  /// 既避开云端冲突，又让 URL 每次都变、绕开浏览器缓存。
  ///
  /// 代价是每次换头像都会在云端留一个旧文件（无签名上传不能查询/删除已有
  /// 资源，清理需要 API Secret）。对「换头像」这种低频操作可以接受；
  /// 需要在控制台按 `reachly/avatars/` 目录定期清理。
  Future<String?> uploadAvatar(
    List<int> bytes, {
    required String publicId,
    String filename = 'avatar.jpg',
    String contentType = 'image/jpeg',
  }) async {
    if (!isConfigured || bytes.isEmpty || bytes.length > maxBytes) return null;
    // 没有唯一 id 就不传 —— 宁可失败，也不要写进那个「所有人共用」的路径。
    if (publicId.trim().isEmpty) return null;

    try {
      final http.MultipartRequest request =
          http.MultipartRequest('POST', _uploadUri)
            ..fields['upload_preset'] = _uploadPreset
            ..fields['folder'] = _folder
            ..fields['public_id'] = publicId.trim()
            ..files.add(
              http.MultipartFile.fromBytes(
                'file',
                bytes,
                filename: filename,
                contentType: parseMediaType(contentType),
              ),
            );

      final http.StreamedResponse response = await _client.send(request);
      if (response.statusCode != 200) return null;

      final Map<String, dynamic> body = jsonDecode(
        await response.stream.bytesToString(),
      ) as Map<String, dynamic>;
      final String? url = body['secure_url'] as String?;
      return (url == null || url.isEmpty) ? null : url;
    } on Object {
      // 网络抖动 / 图片被 preset 拒掉 / 配额用尽都会走到这里。
      // 调用方只需要知道「这次没成功」，具体原因由用户重试解决 ——
      // 把原始异常（含 Cloudinary 内部错误串）给用户看没有意义。
      return null;
    }
  }

  /// `image/png` → `MediaType('image', 'png')`。
  ///
  /// 拿不到合法形态时回退 jpeg —— 上传接口只要求这个字段格式合法，
  /// 真实格式由 Cloudinary 自己嗅探。
  static http.MediaType parseMediaType(String raw) {
    final List<String> parts = raw.split('/');
    if (parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return http.MediaType(parts[0], parts[1]);
    }
    return http.MediaType('image', 'jpeg');
  }

  void dispose() => _client.close();
}
