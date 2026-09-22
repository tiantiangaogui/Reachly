"""把「匿名登录 / 测试登录」这条路径彻底去掉，并补上登录后的云端重连。

## 为什么必须成对改

`FirestoreSync.connect()` 里原本有一句 `signInAnonymously()`：
没有用户时就造一个匿名账号。它有两个真实后果：

  1. 应用会以**匿名账号**的身份把数据写进云端；
  2. 之后用户用 Apple / 邮箱登录，uid 换成另一个，而
     `FirestoreSync` 的 `_uid` 是**连接时**定下的 —— 写入继续落到
     匿名账号名下，且不报任何错。

而 `connectCloud()` 只在 `main()` 里跑一次（**登录之前**），
所以只删匿名登录、不加登录后重连的话，云端会永远连不上
（`_sync ??=` 会一直保持 null）。两者必须一起改。
"""

import pathlib

ROOT = pathlib.Path("lib")

# ── 1) FirestoreSync：只认已登录账号 ────────────────────────────────
p = ROOT / "core/repository/firestore_sync.dart"
s = p.read_text(encoding="utf-8")
old = """  static Future<FirestoreSync?> connect() async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      user ??= (await FirebaseAuth.instance.signInAnonymously()).user;
      if (user == null) return null;
      return FirestoreSync._(FirebaseFirestore.instance, user.uid);
    } on Object catch (e) {"""
new = """  /// 建立云端连接。**只认已登录的账号** —— 没有用户就返回 null，
  /// 应用以纯本地模式运行，等登录完成后再连（见 `completeSignIn`）。
  ///
  /// 这里曾经在没有用户时 `signInAnonymously()` 造一个匿名账号。那是开发期
  /// 的便利，但它会把数据写进一个**匿名账号**名下，而且本对象的 `_uid`
  /// 在连接时就固定了 —— 用户随后登录换成真 uid 也不会更新，
  /// 于是写入继续落到匿名账号里，全程不报错。
  static Future<FirestoreSync?> connect() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return FirestoreSync._(FirebaseFirestore.instance, user.uid);
    } on Object catch (e) {"""
assert old in s, "firestore_sync: 未匹配"
p.write_text(s.replace(old, new, 1), encoding="utf-8")
print("  ✓ firestore_sync.connect() 不再创建匿名账号")

# ── 2) ReachlyStore：refresh + disconnect ───────────────────────────
p = ROOT / "core/repository/reachly_store.dart"
s = p.read_text(encoding="utf-8")
old = """  /// 尝试建立云端连接。失败不抛出 —— 应用照常以本地模式运行。
  Future<void> connectCloud() async {
    _sync ??= await FirestoreSync.connect();
  }"""
new = """  /// 尝试建立云端连接。失败不抛出 —— 应用照常以本地模式运行。
  ///
  /// [refresh] 供**登录之后**使用：那时 uid 变了，必须丢掉按旧 uid
  /// 建立的连接重来，否则后续写入会继续落到旧账号名下。
  Future<void> connectCloud({bool refresh = false}) async {
    if (refresh) _sync = null;
    _sync ??= await FirestoreSync.connect();
  }

  /// 断开云端连接（退出登录时调用）。下次登录会按新 uid 重连 ——
  /// 不断开的话，登出后仍有一个指向旧账号的连接对象活着。
  void disconnectCloud() {
    _sync = null;
  }"""
assert old in s, "reachly_store: 未匹配"
p.write_text(s.replace(old, new, 1), encoding="utf-8")
print("  ✓ reachly_store: connectCloud(refresh) + disconnectCloud")

# ── 3) completeSignIn：登录后重连云端（必须在 ensureProfile 之前）──
p = ROOT / "core/providers/reachly_providers.dart"
s = p.read_text(encoding="utf-8")
old = """    await _store.setUserId(finalUid);
    if (email.isNotEmpty) await _store.setEmail(email);
    await _store.setSignedIn(true);"""
new = """    await _store.setUserId(finalUid);
    if (email.isNotEmpty) await _store.setEmail(email);
    await _store.setSignedIn(true);

    // 云端连接必须在**这一步之后、写任何云端数据之前**重建：
    // 启动时的连接要么不存在（未登录），要么挂在上一账号的 uid 上
    // （见 `FirestoreSync.connect` 的注释）。下面 `ensureProfile` 是登录后
    // 第一次写云端，顺序反过来就会写错账号。
    await _store.connectCloud(refresh: true);"""
assert old in s, "completeSignIn: 未匹配"
s = s.replace(old, new, 1)

# ── 4) signOut：断开云端 ───────────────────────────────────────────
old = """    await _store.setSignedIn(false);
    await AppleAuth.signOut();
    state = state.copyWith(signedIn: false);"""
new = """    await _store.setSignedIn(false);
    // 先断开云端再登出：连接对象里存着旧 uid，留着它会让「登出后」
    // 仍有写入落到旧账号名下。
    _store.disconnectCloud();
    await AppleAuth.signOut();
    state = state.copyWith(signedIn: false);"""
assert old in s, "signOut: 未匹配"
s = s.replace(old, new, 1)
p.write_text(s, encoding="utf-8")
print("  ✓ completeSignIn 重连 + signOut 断开")
