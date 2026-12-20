
package com.example.sibi_assistance

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import java.util.concurrent.atomic.AtomicBoolean

class HornAudioBridge {

    companion object {
        const val EVENT_CHANNEL = "sibi/horn_audio/events"
        const val SAMPLE_RATE = 16000
    }

    private var audioRecord: AudioRecord? = null
    private var eventSink: EventChannel.EventSink? = null
    private var audioThread: Thread? = null

    private val isRecording = AtomicBoolean(false)
    private val mainHandler = Handler(Looper.getMainLooper())

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    fun start() {
        if (isRecording.get()) return

        val minBuffer = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )

        require(minBuffer > 0) {
            "Invalid AudioRecord buffer size: $minBuffer"
        }

        val bufferSize = maxOf(minBuffer, 3200)

        val recorder = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            bufferSize
        )

        require(recorder.state == AudioRecord.STATE_INITIALIZED) {
            "AudioRecord initialization failed"
        }

        audioRecord = recorder
        recorder.startRecording()
        isRecording.set(true)

        audioThread = Thread {
            val buffer = ByteArray(3200)

            while (isRecording.get()) {
                val bytesRead = recorder.read(
                    buffer,
                    0,
                    buffer.size
                )

                if (bytesRead > 0) {
                    val chunk = buffer.copyOf(bytesRead)

                    mainHandler.post {
                        eventSink?.success(chunk)
                    }
                }
            }
        }.apply {
            name = "HornAudioThread"
            start()
        }
    }

    fun stop() {
        isRecording.set(false)

        audioThread?.join(500)
        audioThread = null

        audioRecord?.let {
            try {
                it.stop()
            } catch (_: Exception) {
            }

            it.release()
        }

        audioRecord = null
    }

    fun dispose() {
        stop()
        eventSink = null
    }
}
