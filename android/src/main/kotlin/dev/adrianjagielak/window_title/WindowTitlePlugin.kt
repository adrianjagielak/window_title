package dev.adrianjagielak.window_title

import android.app.Activity
import android.app.ActivityManager
import android.os.Build
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Names the app's task and window.
 *
 * Android has no window title in the desktop sense, and the two surfaces that exist are mostly
 * about accessibility:
 *
 *  - [ActivityManager.TaskDescription.getLabel] is the only per-app title the platform exposes. On
 *    current stock Android, Launcher3's Overview uses it for the task's *content description* while
 *    the visible card title comes from the manifest's `android:label`. Desktop windowing captions on
 *    Android 15/16 use the application label too, and offer no API to change it.
 *  - [Activity.setTitle] lands in `WindowManager.LayoutParams.accessibilityTitle` and therefore in
 *    `AccessibilityWindowInfo.getTitle()`, which is what TalkBack announces for the window.
 *
 * Only the label is set on the task description. Leaving the icon and the colours unset means they
 * keep falling through to the values from the app's theme, which is how `setTaskDescription`
 * resolves properties it is not given.
 *
 * `Activity.setTaskDescription` already ignores a description equal to the current one, and the
 * Dart side never sends an unchanged title, so a running clock costs one binder transaction per
 * visible change and nothing in between.
 */
class WindowTitlePlugin :
    FlutterPlugin,
    MethodCallHandler,
    ActivityAware {
    private var channel: MethodChannel? = null
    private var activity: Activity? = null

    /** Kept so that a title set before the activity attached is not lost. */
    private var pendingTitle: String? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME).apply {
            setMethodCallHandler(this@WindowTitlePlugin)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(
        call: MethodCall,
        result: Result,
    ) {
        when (call.method) {
            "setTitle" -> {
                val title = call.argument<String>("title").orEmpty()
                pendingTitle = title
                apply(title)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun apply(title: String) {
        val activity = this.activity ?: return
        activity.runOnUiThread {
            activity.title = title
            val description =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    ActivityManager.TaskDescription.Builder().setLabel(title).build()
                } else {
                    @Suppress("DEPRECATION")
                    ActivityManager.TaskDescription(title)
                }
            activity.setTaskDescription(description)
        }
    }

    // ── ActivityAware ─────────────────────────────────────────────────────────

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        pendingTitle?.let(::apply)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    private companion object {
        const val CHANNEL_NAME = "window_title"
    }
}
