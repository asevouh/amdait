package com.example.amdait

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS
import android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM
import android.provider.Settings.EXTRA_APP_PACKAGE
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/** Lets native code reach the Flutter engine of the app while there is one. */
object FlutterBridge {
    private val main by lazy { Handler(Looper.getMainLooper()) }
    var channel: MethodChannel? = null

    fun notifyDataChanged() {
        main.post { channel?.invokeMethod("dataChanged", null) }
    }
}

/** Implements the channel declared in lib/platform/native_bridge.dart. */
class NativeChannel(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "amdait/native")
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** The call waiting for a system dialog or picker. */
    private var pending: MethodChannel.Result? = null
    private var pendingContent: String? = null

    init {
        channel.setMethodCallHandler(this)
        FlutterBridge.channel = channel
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        if (FlutterBridge.channel === channel) FlutterBridge.channel = null
        io.shutdown()
    }

    fun dateChanged() = channel.invokeMethod("dateChanged", null)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "sync" -> SyncCoordinator.request(activity) { result.success(null) }
                "areNotificationsAllowed" -> result.success(notificationsAllowed())
                "requestNotificationPermission" -> requestPermission(result)
                "openNotificationSettings" -> {
                    activity.startActivity(
                        Intent(ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(EXTRA_APP_PACKAGE, activity.packageName),
                    )
                    result.success(null)
                }
                "canScheduleExactAlarms" -> result.success(
                    Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                        activity.getSystemService(AlarmManager::class.java)
                            .canScheduleExactAlarms(),
                )
                "openExactAlarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        activity.startActivity(
                            Intent(
                                ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:${activity.packageName}"),
                            ),
                        )
                    }
                    result.success(null)
                }
                "saveTextFile" -> saveTextFile(call, result)
                "openTextFile" -> openTextFile(result)
                "setIcons" -> setIcons(call, result)
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            pending = null
            pendingContent = null
            result.error("native_error", error.message, null)
        }
    }

    private fun setIcons(call: MethodCall, result: MethodChannel.Result) {
        val icons = (call.arguments as Map<*, *>).entries.associate {
            it.key as String to (it.value as Number).toInt()
        }
        if (NativeState(activity).setIcons(icons)) SyncCoordinator.request(activity)
        result.success(null)
    }

    private fun notificationsAllowed() =
        activity.getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    private fun requestPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(notificationsAllowed())
            return
        }
        if (!claim(result)) return
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_PERMISSION,
        )
    }

    private fun saveTextFile(call: MethodCall, result: MethodChannel.Result) {
        val name = call.argument<String>("name")
        val content = call.argument<String>("content")
        if (name == null || content == null) {
            result.error("bad_arguments", "name and content are required", null)
            return
        }
        if (!claim(result)) return
        pendingContent = content
        activity.startActivityForResult(
            Intent(Intent.ACTION_CREATE_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("application/json")
                .putExtra(Intent.EXTRA_TITLE, name),
            REQUEST_SAVE,
        )
    }

    private fun openTextFile(result: MethodChannel.Result) {
        if (!claim(result)) return
        activity.startActivityForResult(
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                // Providers often report JSON backups under other types.
                .setType("*/*"),
            REQUEST_OPEN,
        )
    }

    private fun claim(result: MethodChannel.Result): Boolean {
        if (pending != null) {
            result.error("busy", "Another request is already in progress", null)
            return false
        }
        pending = result
        return true
    }

    private fun takePending(): MethodChannel.Result? = pending.also { pending = null }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode == REQUEST_PERMISSION) takePending()?.success(notificationsAllowed())
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_SAVE && requestCode != REQUEST_OPEN) return
        val content = pendingContent
        pendingContent = null
        val result = takePending() ?: return
        val uri = data?.data?.takeIf { resultCode == Activity.RESULT_OK }
        if (requestCode == REQUEST_SAVE) {
            if (uri == null || content == null) {
                result.success(false)
            } else {
                inBackground(result, "write_failed") { write(uri, content) }
            }
        } else {
            if (uri == null) {
                result.success(null)
            } else {
                inBackground(result, "read_failed") { read(uri) }
            }
        }
    }

    private class FileTooLarge : Exception("The file exceeds the size limit")

    private fun inBackground(result: MethodChannel.Result, code: String, work: () -> Any) {
        io.execute {
            val outcome = runCatching(work)
            main.post {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = {
                        val errorCode = if (it is FileTooLarge) "file_too_large" else code
                        result.error(errorCode, it.message, null)
                    },
                )
            }
        }
    }

    private fun write(uri: Uri, content: String): Boolean {
        // "wt" truncates, so overwriting a longer file leaves no trailing bytes.
        val stream = checkNotNull(activity.contentResolver.openOutputStream(uri, "wt")) {
            "Cannot open the file for writing"
        }
        stream.use { it.write(content.toByteArray(Charsets.UTF_8)) }
        return true
    }

    private fun read(uri: Uri): String {
        val stream = checkNotNull(activity.contentResolver.openInputStream(uri)) {
            "Cannot open the file for reading"
        }
        val bytes = ByteArrayOutputStream()
        stream.use {
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = it.read(buffer)
                if (count < 0) break
                if (bytes.size() + count > MAX_FILE_BYTES) throw FileTooLarge()
                bytes.write(buffer, 0, count)
            }
        }
        return bytes.toString("UTF-8").removePrefix("\uFEFF")
    }

    private companion object {
        const val REQUEST_PERMISSION = 7001
        const val REQUEST_SAVE = 7002
        const val REQUEST_OPEN = 7003
        const val MAX_FILE_BYTES = 50 * 1024 * 1024
    }
}
