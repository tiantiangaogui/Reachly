import 'package:flutter/material.dart';

/// Reachly 品牌标识（火焰 + 心形）。
///
/// ## 为什么从 CustomPaint 改成图片资源
///
/// 原来这里是用 `CustomPaint` 画的一个**近似火焰**（几何数据来自原型的 SVG path），
/// 它有两个问题：
///   1. **和品牌资产不一致** —— 真正的 logo 里心形是主体之一，而手绘版本没有心形，
///      渐变方向也不同。同一个产品在启动页与商店页露出两个不同的标识。
///   2. 手绘 path 是「照着原型描」的产物，原型一改就得重描一遍。
///
/// 现在直接用资产 `assets/logo/reachly-mark.png` —— 从 1024 源图
/// 抠底 + 紧裁而来（见 `tool/make_logo_assets.py`），
/// 与 App 图标、Web 图标同源，三处不会再漂。
///
/// ## 尺寸约定
///
/// [size] 是**外框宽度**，外框高为 `size * 1.2`（沿用改造前的框，
/// 三个调用点的布局因此完全不用动）。
/// 标识本身宽高比约 0.75，用 `BoxFit.contain` 居中 —— 它按高度撑满，
/// 实际宽度约为 `size * 0.9`，**不会被拉伸变形**。
class FlameLogo extends StatelessWidget {
  const FlameLogo({super.key, this.size = 48});

  final double size;

  static const String assetPath = 'assets/logo/reachly-mark.png';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.2,
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        // 256px 的资产要缩到 40~90px 显示，用 cubic 让渐变边缘更干净。
        filterQuality: FilterQuality.high,
        // 标识是装饰性的：登录页紧挨着就有文字 "Reachly"，
        // 启动页读出一个「图片」也没有信息量。不进无障碍树，
        // 免得读屏把品牌名念两遍。
        excludeFromSemantics: true,
      ),
    );
  }
}
