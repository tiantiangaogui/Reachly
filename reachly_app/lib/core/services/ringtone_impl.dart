/// 条件实现要满足的接口。
///
/// 单独一个文件是为了让两个实现都 `import` 它 —— 如果接口写在
/// `ringtone_player.dart` 里，两个实现就得反过来 import 那个文件，
/// 而它又条件导入它们，形成环。
library;

abstract interface class RingtoneImpl {
  /// 开始循环播放。**可重复调用**（已经是播放中就什么都不做）。
  Future<void> start();

  /// 停止并释放。**可重复调用**。
  Future<void> stop();
}
