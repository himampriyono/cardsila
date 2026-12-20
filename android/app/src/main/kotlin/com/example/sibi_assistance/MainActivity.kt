
package com.example.sibi_assistance

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

import android.content.Intent
import android.os.Build

class MainActivity : FlutterActivity() {

    companion object {
        private const val AUDIO_PERMISSION_REQUEST = 1001
    }

    private lateinit var bridge: HandLandmarkerBridge
    private lateinit var hornAudioBridge: HornAudioBridge

    private var pendingAudioStartResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(flutterEngine)

        
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "wicara/background_service"
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "start" -> {
                    try {
                        val intent = Intent(
                            this,
                            WicaraForegroundService::class.java
                        ).apply {
                            action = WicaraForegroundService.ACTION_START
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }

                        result.success(true)

                    } catch (e: Exception) {
                        result.error(
                            "SERVICE_START_ERROR",
                            e.message,
                            null
                        )
                    }
                }

                "stop" -> {
                    stopService(
                        Intent(this, WicaraForegroundService::class.java)
                    )
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }


        // Hand Landmarker
        bridge = HandLandmarkerBridge(applicationContext)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sibi/hand_landmarker"
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "initialize" -> {
                    try {
                        bridge.initialize()
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("INIT_ERROR", e.message, null)
                    }
                }

                "processJpeg" -> {
                    val bytes = call.arguments as? ByteArray

                    if (bytes == null) {
                        result.error(
                            "PROCESS_ERROR",
                            "Invalid JPEG data",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    bridge.processJpeg(bytes) { error ->
                        if (error == null) {
                            result.success(null)
                        } else {
                            result.error(
                                "PROCESS_ERROR",
                                error,
                                null
                            )
                        }
                    }
                }

                "dispose" -> {
                    bridge.close()
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HandLandmarkerBridge.EVENT_CHANNEL
        ).setStreamHandler(
            object : EventChannel.StreamHandler {

                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink
                ) {
                    bridge.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    bridge.setEventSink(null)
                }
            }
        )

        // Horn Audio
        hornAudioBridge = HornAudioBridge()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "sibi/horn_audio"
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "start" -> {
                    if (
                        checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                        == PackageManager.PERMISSION_GRANTED
                    ) {
                        try {
                            hornAudioBridge.start()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "AUDIO_START_ERROR",
                                e.message,
                                null
                            )
                        }
                    } else {
                        pendingAudioStartResult = result

                        requestPermissions(
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            AUDIO_PERMISSION_REQUEST
                        )
                    }
                }

                "stop" -> {
                    hornAudioBridge.stop()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HornAudioBridge.EVENT_CHANNEL
        ).setStreamHandler(
            object : EventChannel.StreamHandler {

                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink
                ) {
                    hornAudioBridge.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    hornAudioBridge.setEventSink(null)
                }
            }
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(
            requestCode,
            permissions,
            grantResults
        )

        if (requestCode == AUDIO_PERMISSION_REQUEST) {

            val result = pendingAudioStartResult
            pendingAudioStartResult = null

            if (grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            ) {
                try {
                    hornAudioBridge.start()
                    result?.success(true)
                } catch (e: Exception) {
                    result?.error(
                        "AUDIO_START_ERROR",
                        e.message,
                        null
                    )
                }
            } else {
                result?.error(
                    "AUDIO_PERMISSION_DENIED",
                    "Microphone permission denied",
                    null
                )
            }
        }
    }

    override fun onDestroy() {
        if (::bridge.isInitialized) {
            bridge.close()
        }

        if (::hornAudioBridge.isInitialized) {
            hornAudioBridge.dispose()
        }

        super.onDestroy()
    }
}
