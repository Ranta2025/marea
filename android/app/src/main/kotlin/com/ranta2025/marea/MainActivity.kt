package com.ranta2025.marea

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * The only activity. Bridges the in-app updater (lib/services/updater.dart) and
 * the phone settings that reminders depend on (lib/services/notifications.dart).
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "marea/updater")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "appVersion" -> result.success(appVersion())
                    "cacheDir" -> result.success(cacheDir?.absolutePath)
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("bad_args", "path is required", null)
                        } else {
                            result.success(installApk(File(path)))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "marea/widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        CycleWidget.save(this, call.arguments<Map<String, Any?>>()!!)
                        result.success(null)
                    }
                    "add" -> result.success(CycleWidget.add(this))
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "marea/phone")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "neverSleeps" -> result.success(
                        getSystemService(PowerManager::class.java)
                            .isIgnoringBatteryOptimizations(packageName)
                    )
                    "askNeverSleep" -> result.success(
                        open(
                            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                                .setData(Uri.parse("package:$packageName"))
                        )
                    )
                    "openNotificationSettings" -> result.success(
                        open(
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                appDetails()
                            }
                        )
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun appDetails() =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(Uri.parse("package:$packageName"))

    /** Some phones lack a screen; the details of the app are always there. */
    private fun open(intent: Intent): Boolean =
        try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            startActivity(appDetails())
            false
        }

    private fun appVersion(): Map<String, Any> {
        val info = packageManager.getPackageInfo(packageName, 0)
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode.toInt()
        } else {
            @Suppress("DEPRECATION")
            info.versionCode
        }
        return mapOf("name" to (info.versionName ?: ""), "code" to code)
    }

    /** Opens the system installer, or the permission screen the first time. */
    private fun installApk(apk: File): String =
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName"),
                    )
                )
                "permission"
            } else {
                val uri = FileProvider.getUriForFile(this, "$packageName.updates", apk)
                startActivity(
                    Intent(Intent.ACTION_VIEW)
                        .setDataAndType(uri, "application/vnd.android.package-archive")
                        .addFlags(
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK
                        )
                )
                "started"
            }
        } catch (e: Exception) {
            Log.w("Updater", "The installer did not open", e)
            "error"
        }
}
