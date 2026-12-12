package com.example.homebase__app

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

// 端末の通知を受け取るNotificationListenerService。LINEの通知からグループ名とメッセージ内容を抽出し、
// NotificationEventBridge経由でFlutterへイベントを送信する。
class LineNotificationListener : NotificationListenerService() {
    // LINEアプリのパッケージ名定数を保持する。
    companion object {
        private const val LINE_PACKAGE_NAME = "jp.naver.line.android"
    }

    // 通知が投稿されたときにシステムから呼ばれる。LINE以外の通知は無視する。
    // グループ名を検出したら保存して"groupCandidateDetected"イベントを送り、選択中グループと一致する場合は
    // タイトル・本文などを含む"lineMessage"イベントを送信する（主要項目がすべて空なら送信しない）。
    override fun onNotificationPosted(
        statusBarNotification: StatusBarNotification?,
    ) {
        val sbn = statusBarNotification ?: return

        if (sbn.packageName != LINE_PACKAGE_NAME) {
            return
        }

        val notification = sbn.notification
        val extras = notification.extras

        val title =
            extras
                .getCharSequence(Notification.EXTRA_TITLE)
                ?.toString()
                ?.trim()
                .orEmpty()

        val text =
            extras
                .getCharSequence(Notification.EXTRA_TEXT)
                ?.toString()
                ?.trim()
                .orEmpty()

        val bigText =
            extras
                .getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?.toString()
                ?.trim()
                .orEmpty()

        val subText =
            extras
                .getCharSequence(Notification.EXTRA_SUB_TEXT)
                ?.toString()
                ?.trim()
                .orEmpty()

        val conversationTitle =
            extras
                .getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)
                ?.toString()
                ?.trim()
                .orEmpty()

        val effectiveText =
            when {
                text.isNotEmpty() -> text
                bigText.isNotEmpty() -> bigText
                else -> ""
            }

        val isGroupSummary =
            (notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0

        val detectedGroupName =
            detectGroupName(
                conversationTitle = conversationTitle,
                subText = subText,
            )

        if (detectedGroupName != null) {
            LineGroupPreferences.addDetectedGroup(
                applicationContext,
                detectedGroupName,
            )

            NotificationEventBridge.emit(
                mapOf(
                    "eventType" to "groupCandidateDetected",
                    "groupName" to detectedGroupName,
                ),
            )
        }

        val selectedGroup =
            LineGroupPreferences.getSelectedGroup(applicationContext)

        if (selectedGroup == null || detectedGroupName != selectedGroup) {
            return
        }

        if (
            title.isEmpty() &&
            effectiveText.isEmpty() &&
            subText.isEmpty() &&
            conversationTitle.isEmpty()
        ) {
            return
        }

        val event =
            mapOf(
                "eventType" to "lineMessage",
                "packageName" to sbn.packageName,
                "notificationKey" to sbn.key,
                "postedAt" to sbn.postTime,
                "title" to title,
                "text" to effectiveText,
                "subText" to subText,
                "conversationTitle" to conversationTitle,
                "groupName" to detectedGroupName,
                "isGroupSummary" to isGroupSummary,
            )

        NotificationEventBridge.emit(event)
    }

    // 会話タイトルを優先し、なければサブテキストをグループ名として返す。どちらも空白ならnullを返す。
    private fun detectGroupName(
        conversationTitle: String,
        subText: String,
    ): String? {
        return when {
            conversationTitle.isNotBlank() ->
                conversationTitle.trim()

            subText.isNotBlank() ->
                subText.trim()

            else -> null
        }
    }
}
