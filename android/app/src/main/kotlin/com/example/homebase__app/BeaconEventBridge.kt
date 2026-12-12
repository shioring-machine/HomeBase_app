package com.example.homebase__app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

// ビーコン関連イベントをFlutterのEventChannelへ送信する橋渡し用object。
object BeaconEventBridge {
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    // FlutterからのEventChannel購読開始時に呼ばれ、送信先のEventSinkを保持する。
    fun attach(sink: EventChannel.EventSink) {
        eventSink = sink
    }

    // EventChannel購読解除時に呼ばれ、保持しているEventSinkを破棄する。
    fun detach() {
        eventSink = null
    }

    // イベントのMapをメインスレッド上でFlutterへ送信する(未購読時は何もしない)。
    fun emit(event: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }

    // エラーコード・メッセージ・詳細をメインスレッド上でFlutterへエラーイベントとして送信する。
    fun emitError(
        code: String,
        message: String,
        details: Any? = null,
    ) {
        mainHandler.post {
            eventSink?.error(
                code,
                message,
                details,
            )
        }
    }
}