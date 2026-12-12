package com.example.homebase__app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

// LINE通知関連のイベントをFlutterのEventChannel（homebase__app/notification_events）へ中継するシングルトン。
object NotificationEventBridge {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    // Flutter側の購読開始時に、受け取ったEventSinkを保持する。
    fun attach(sink: EventChannel.EventSink) {
        eventSink = sink
    }

    // 保持しているEventSinkを破棄し、以降のイベント送信を止める。
    fun detach() {
        eventSink = null
    }

    // イベントMapをメインスレッドに投げてEventSinkへ送信する（未接続時は何もしない）。
    // LineNotificationListenerが通知を処理したときに呼ばれる。
    fun emit(event: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }
}
