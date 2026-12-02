package health.zmen.zmen_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Verify Email's "Open my email app" (ELE-135): the default email
        // app's main screen. Returns false when there is none.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zmen/email_app")
            .setMethodCallHandler { call, result ->
                if (call.method != "openEmailApp") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val intent = Intent.makeMainSelectorActivity(
                    Intent.ACTION_MAIN,
                    Intent.CATEGORY_APP_EMAIL,
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                try {
                    startActivity(intent)
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
            }
    }
}
