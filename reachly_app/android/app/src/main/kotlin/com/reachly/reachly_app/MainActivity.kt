package com.reachly.reachly_app

import android.Manifest
import android.content.pm.PackageManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 通话前的运行时权限申请（Android 6+）。
 *
 * 只认得摄像头与麦克风两样权限。刻意不引 `permission_handler`：那个插件
 * 具备申请定位/通讯录等一切权限的能力，与上架清单「不读通讯录、不收集
 * 定位」的声明冲突。通道另一端见 lib/core/services/call_permissions.dart。
 */
class MainActivity : FlutterActivity() {
    private val pendingLock = Any()
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "reachly/call_permissions"
        ).setMethodCallHandler { call, result ->
            if (call.method != "ensureCallPermissions") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val video = call.argument<Boolean>("video") ?: false
            val wanted = buildList {
                add(Manifest.permission.RECORD_AUDIO)
                if (video) add(Manifest.permission.CAMERA)
            }
            val missing = wanted.filter {
                ContextCompat.checkSelfPermission(this, it) !=
                    PackageManager.PERMISSION_GRANTED
            }
            if (missing.isEmpty()) {
                result.success(true)
                return@setMethodCallHandler
            }
            synchronized(pendingLock) {
                if (pending != null) {
                    // 已有一次申请在途（第二通电话撞进来）：不让它把第一通的
                    // 结果抢走。返回 false 只代表「这次没拿到」，通话照常尝试。
                    result.success(false)
                    return@setMethodCallHandler
                }
                pending = result
            }
            ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQUEST_CODE)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_CODE) return
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        synchronized(pendingLock) {
            pending?.success(granted)
            pending = null
        }
    }

    companion object {
        // 与 Flutter 侧的调用一一对应；挑一个不冲突的值即可。
        private const val REQUEST_CODE = 4211
    }
}
