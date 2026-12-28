package de.scheub.flutter_city_frontend

import android.content.Context
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // For the music (lib/services/music): silent with the phone on silent, and beside no music of the player's own.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rivalburg/music").setMethodCallHandler { call, result ->
            if (call.method != "mustStaySilent") return@setMethodCallHandler result.notImplemented()
            val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            // While the game plays, the active music is its own.
            val playing = call.argument<Boolean>("playing") == true
            result.success(audio.ringerMode != AudioManager.RINGER_MODE_NORMAL || (!playing && audio.isMusicActive))
        }
        // The age group the law asks the app to ask for (lib/services/age_signal); nothing comes back.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rivalburg/age").setMethodCallHandler { call, result ->
            if (call.method != "ask") return@setMethodCallHandler result.notImplemented()
            AgeSignal.ask(this)
            result.success(null)
        }
    }
}
