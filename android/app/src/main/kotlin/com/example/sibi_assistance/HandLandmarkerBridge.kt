package com.example.sibi_assistance

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper

import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker

import io.flutter.plugin.common.EventChannel

import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

import android.os.SystemClock

class HandLandmarkerBridge(
    private val context: Context
) {
    companion object {
        const val EVENT_CHANNEL = "sibi/hand_landmarker_events"
    }

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val closed = AtomicBoolean(false)
    private var lastVideoTimestampMs = 0L

    @Volatile
    private var handLandmarker: HandLandmarker? = null

    private var eventSink: EventChannel.EventSink? = null

    fun initialize() {
        if (handLandmarker != null) return

        val baseOptions = BaseOptions.builder()
            .setModelAssetPath("hand_landmarker.task")
            .build()

        val options = HandLandmarker.HandLandmarkerOptions.builder()
            .setBaseOptions(baseOptions)
            .setNumHands(1)
            .setMinHandDetectionConfidence(0.1f)
            .setMinHandPresenceConfidence(0.1f)
            .setMinTrackingConfidence(0.15f)
            .setRunningMode(RunningMode.VIDEO)
            .build()

        handLandmarker = HandLandmarker.createFromOptions(
            context,
            options
        )
    }

    fun processJpeg(
        bytes: ByteArray,
        onComplete: (String?) -> Unit
    ) {
        if (closed.get()) {
            onComplete("MediaPipe sudah ditutup.")
            return
        }

        try {
            executor.execute {
                var bitmap: Bitmap? = null

                try {
                    val detector = handLandmarker
                        ?: throw IllegalStateException(
                            "HandLandmarker belum diinisialisasi."
                        )

                    bitmap = BitmapFactory.decodeByteArray(
                        bytes,
                        0,
                        bytes.size
                    ) ?: throw IllegalArgumentException(
                        "JPEG tidak dapat didecode."
                    )

                    val mpImage = BitmapImageBuilder(bitmap).build()

                    val timestampMs = maxOf(
                        SystemClock.uptimeMillis(),
                        lastVideoTimestampMs + 1
                    )

                    lastVideoTimestampMs = timestampMs

                    val result = detector.detectForVideo(
                        mpImage,
                        timestampMs
                    )

                    val hands = result.landmarks().map { hand ->
                        mapOf(
                            "landmarks" to hand.map { landmark ->
                                mapOf(
                                    "x" to landmark.x(),
                                    "y" to landmark.y(),
                                    "z" to landmark.z()
                                )
                            }
                        )
                    }

                    val payload = mapOf("hands" to hands)

                    mainHandler.post {
                        eventSink?.success(payload)
                        onComplete(null)
                    }

                } catch (e: Exception) {
                    mainHandler.post {
                        onComplete(e.message ?: "MediaPipe error")
                    }
                } finally {
                    bitmap?.recycle()
                }
            }
        } catch (e: Exception) {
            onComplete(e.message ?: "Executor error")
        }
    }

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    fun close() {
        if (!closed.compareAndSet(false, true)) return

        eventSink = null

        executor.execute {
            handLandmarker?.close()
            handLandmarker = null
        }

        executor.shutdown()
    }
}