package uz.twivdev.vaqtida

import android.content.Intent
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /// The sound being previewed in Settings; a new preview stops it.
    private var preview: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uz.twivdev.vaqtida/system")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // The app's own notification page: once Android stops showing
                    // its permission dialog, the switch there is the only way back.
                    "openNotificationSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                            )
                        } catch (e: Exception) {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.fromParts("package", packageName, null),
                                ),
                            )
                        }
                        result.success(null)
                    }
                    // A reminder sound, played the way a notification plays it
                    // (ringer mode and notification volume apply): res/raw by
                    // name, or the phone's own notification sound for null.
                    "playSound" -> {
                        val raw = call.argument<String>("raw")
                        val uri = if (raw == null) {
                            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        } else {
                            Uri.parse("android.resource://$packageName/raw/$raw")
                        }
                        preview?.stop()
                        preview = RingtoneManager.getRingtone(this, uri)?.apply {
                            audioAttributes = AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()
                            play()
                        }
                        result.success(preview != null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onStop() {
        preview?.stop()
        super.onStop()
    }
}
