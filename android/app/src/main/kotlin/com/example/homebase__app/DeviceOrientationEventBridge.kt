package com.example.homebase__app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

// 端末の向き(伏せ置き検出)イベントをFlutterのEventChannelへ送信する橋渡し用object。
object DeviceOrientationEventBridge {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    // FlutterからのEventChannel購読開始時に呼ばれ、メインスレッド上で送信先のEventSinkを保持する。
    fun attach(sink: EventChannel.EventSink) {
        mainHandler.post {
            eventSink = sink
        }
    }

    // EventChannel購読解除時に呼ばれ、メインスレッド上で保持しているEventSinkを破棄する。
    fun detach() {
        mainHandler.post {
            eventSink = null
        }
    }

    // イベントのMapをメインスレッド上でFlutterへ送信する(未購読時は何もしない)。
    fun emit(event: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }
}