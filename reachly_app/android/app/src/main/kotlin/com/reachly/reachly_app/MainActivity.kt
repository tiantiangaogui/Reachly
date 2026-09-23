package com.reachly.reachly_app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 摄像头 / 麦克风的运行时权限（Android 6+）。
 *
 * 三个方法：
 *   - `status`      只读当前状态（权限页进入时同步真实的勾选态）
 *   - `request`     发起申请（权限页的 Allow、通话 join 前的兜底）
 *   - `openSettings` 跳系统设置页（被永久拒绝后系统不再弹窗，只能手动开）
 *
 * 只认得这两样权限。刻意不引 `permission_handler`：那个插件具备申请定位/
 * 通讯录等一切权限的能力，与上架清单「不读通讯录、不收集定位」的声明冲突。
 * 通道另一端见 lib/core/services/call_permissions.dart。
 */
class MainActivity : FlutterActivity() {
    private val pendingLock = Any()
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(status())
                    "request" -> requestCallPermissions(
                        camera = call.argument<Boolean>("camera") ?: false,
                        microphone = call.argument<Boolean>("microphone") ?: false,
                        result = result,
                    )
                    "openSettings" -> result.success(openAppSettings())
                    else -> result.notImplemented()
                }
            }
    }

    /** 当前授权状态。始终回两个键，调用方不必区分「键不存在」与「拒绝」。 */
    private fun status(): Map<String, Boolean> = mapOf(
        "camera" to isGranted(Manifest.permission.CAMERA),
        "microphone" to isGranted(Manifest.permission.RECORD_AUDIO),
    )

    private fun isGranted(permission: String): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestCallPermissions(
        camera: Boolean,
        microphone: Boolean,
        result: MethodChannel.Result,
    ) {
        // 只申请缺的那些 —— 已授予的再申请，系统虽然不弹窗但会立刻回调，
        // 会让调用方误以为「刚申请过」。
        val missing = buildList {
            if (microphone && !isGranted(Manifest.permission.RECORD_AUDIO)) {
                add(Manifest.permission.RECORD_AUDIO)
            }
            if (camera && !isGranted(Manifest.permission.CAMERA)) {
                add(Manifest.permission.CAMERA)
            }
        }
        if (missing.isEmpty()) {
            result.success(status())
            return
        }
        synchronized(pendingLock) {
            if (pending != null) {
                // 已有一次申请在途（权限页与通话 join 撞上）：不让它把先到的
                // 结果抢走，直接回当前状态，调用方按状态自行判断。
                result.success(status())
                return
            }
            pending = result
        }
        ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQUEST_CODE)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_CODE) return
        // 回「申请后的真实状态」而不是「这次有没有点允许」：一次申请可能带上
        // 两样权限，用户可能只同意其中一个。
        synchronized(pendingLock) {
            pending?.success(status())
            pending = null
        }
    }

    private fun openAppSettings(): Boolean = try {
        startActivity(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            )
        )
        true
    } catch (e: Exception) {
        false
    }

    companion object {
        private const val CHANNEL = "reachly/call_permissions"

        // 与 Flutter 侧的调用一一对应；挑一个不冲突的值即可。
        private const val REQUEST_CODE = 4211
    }
}
