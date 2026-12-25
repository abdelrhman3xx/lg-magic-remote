package com.home.lgremote.lg_magic_remote

import android.content.Context
import android.net.wifi.WifiManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.home.lgremote/platform"
    private var multicastLock: WifiManager.MulticastLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppDataDir" -> {
                        try {
                            result.success(applicationContext.filesDir.absolutePath)
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    }

                    "acquireMulticastLock" -> {
                        try {
                            val wifiManager = applicationContext
                                .getSystemService(Context.WIFI_SERVICE) as? WifiManager
                            if (wifiManager != null) {
                                if (multicastLock == null) {
                                    multicastLock = wifiManager.createMulticastLock("lg_remote_ssdp").apply {
                                        setReferenceCounted(false)
                                    }
                                }
                                if (multicastLock?.isHeld == false) {
                                    multicastLock?.acquire()
                                }
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    "releaseMulticastLock" -> {
                        releaseLockSafely()
                        result.success(true)
                    }

                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            try {
                                if (enabled) {
                                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                } else {
                                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                }
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun releaseLockSafely() {
        try {
            if (multicastLock?.isHeld == true) {
                multicastLock?.release()
            }
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        releaseLockSafely()
        super.onDestroy()
    }
}
