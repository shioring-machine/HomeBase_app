package com.example.homebase__app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

// フォーカス状態イベントをFlutterのEventChannel（homebase__app/focus_events）へ送るための橋渡しシングルトン。
// EventSinkの操作はすべてメインスレッドのHandler経由で行う。
object FocusEventBridge {
    private val mainHandler =
        Handler(Looper.getMainLooper())

    @Volatile
    private var eventSink:
        EventChannel.EventSink? = null

    // Flutter側がイベント購読を開始したときに、受け取ったEventSinkをメインスレッド上で保持する。
    fun attach(
        sink: EventChannel.EventSink,
    ) {
        mainHandler.post {
            eventSink = sink
        }
    }

    // 購読終了時やActivity破棄時に、保持しているEventSinkをメインスレッド上で破棄する。
    fun detach() {
        mainHandler.post {
            eventSink = null
        }
    }

    // イベントMapをメインスレッドからEventSinkへ送信する（未接続時は何もしない）。
    fun emit(
        event: Map<String, Any?>,
    ) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }
}