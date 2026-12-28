package com.shunshi.app

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.shunshi.app/voice"
    private val WIDGET_CHANNEL = "com.shunshi.app/home_widget"
    private val VOICE_REQUEST_CODE = 1001
    private var voiceResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        rememberRouteFrom(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startListening" -> {
                    voiceResult = result
                    val locale = call.argument<String>("locale") ?: "zh_CN"
                    startVoiceInput(locale)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveSnapshot" -> {
                    val data = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    HomeWidgetStore.save(this, data)
                    result.success(true)
                }
                "reloadWidgets" -> {
                    ShunshiHomeWidgetProvider.reloadAll(this)
                    result.success(true)
                }
                "consumeLaunchRoute" -> result.success(HomeWidgetStore.consumeLaunchRoute(this))
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        rememberRouteFrom(intent)
    }

    private fun rememberRouteFrom(intent: Intent?) {
        val extra = intent?.getStringExtra(HomeWidgetStore.KEY_LAUNCH_ROUTE)
        val fromUri = intent?.data?.path
        HomeWidgetStore.rememberLaunchRoute(this, extra ?: fromUri)
    }

    private fun startVoiceInput(locale: String) {
        try {
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_PROMPT, "请说话...")
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            startActivityForResult(intent, VOICE_REQUEST_CODE)
        } catch (e: Exception) {
            voiceResult?.success(mapOf("error" to "语音识别不可用: ${e.localizedMessage}"))
            voiceResult = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == VOICE_REQUEST_CODE) {
            val result = voiceResult ?: return
            voiceResult = null

            if (resultCode == Activity.RESULT_OK && data != null) {
                val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                val text = matches?.firstOrNull() ?: ""
                result.success(mapOf("text" to text))
            } else if (resultCode == Activity.RESULT_CANCELED) {
                result.success(mapOf("text" to "", "error" to "用户取消"))
            } else {
                result.success(mapOf("error" to "识别失败(resultCode=$resultCode)"))
            }
        }
    }
}
