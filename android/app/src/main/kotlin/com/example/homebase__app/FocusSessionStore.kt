package com.example.homebase__app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

// フォーカスセッションの進行中データと終了済み履歴（最大50件）をSharedPreferencesにJSONで保存するクラス。
class FocusSessionStore(context: Context) {
    // 保存先名・キー名・履歴の最大保持件数を定義する。
    companion object {
        private const val PREFERENCES_NAME = "homebase_focus_sessions"
        private const val KEY_HISTORY = "history"
        private const val KEY_ACTIVE = "active"
        private const val MAX_HISTORY_COUNT = 50
    }

    private val preferences = context.applicationContext.getSharedPreferences(
        PREFERENCES_NAME,
        Context.MODE_PRIVATE,
    )

    // 新しいセッションID（UUID）で進行中セッションを作成・保存し、そのActiveSessionを返す。
    @Synchronized
    fun beginSession(
        startedElapsedRealtime: Long,
        startedEpochMillis: Long,
    ): ActiveSession {
        val session = ActiveSession(
            sessionId = UUID.randomUUID().toString(),
            startedElapsedRealtime = startedElapsedRealtime,
            startedEpochMillis = startedEpochMillis,
            lastCheckpointElapsedRealtime = startedElapsedRealtime,
            lastCheckpointEpochMillis = startedEpochMillis,
        )
        preferences.edit().putString(KEY_ACTIVE, session.toJson().toString()).apply()
        return session
    }

    // 進行中セッションの最終チェックポイント時刻を更新・保存して返す。進行中セッションがなければnullを返す。
    @Synchronized
    fun checkpointActiveSession(
        elapsedRealtime: Long,
        epochMillis: Long,
    ): ActiveSession? {
        val active = readActiveSession() ?: return null
        val updated = active.copy(
            lastCheckpointElapsedRealtime = elapsedRealtime,
            lastCheckpointEpochMillis = epochMillis,
        )
        preferences.edit().putString(KEY_ACTIVE, updated.toJson().toString()).apply()
        return updated
    }

    // 進行中セッションを終了時刻までの経過時間でCOMPLETEDとして履歴に追加し、進行中データを削除する。
    // 作成したStoredSessionを返す（進行中セッションがなければnull）。
    @Synchronized
    fun completeActiveSession(
        endedElapsedRealtime: Long,
        endedEpochMillis: Long,
        reason: String,
    ): StoredSession? {
        val active = readActiveSession() ?: return null
        val durationMillis = (
            endedElapsedRealtime - active.startedElapsedRealtime
        ).coerceAtLeast(0L)
        val completed = StoredSession(
            sessionId = active.sessionId,
            startedEpochMillis = active.startedEpochMillis,
            endedEpochMillis = endedEpochMillis,
            durationMillis = durationMillis,
            endReason = reason,
            status = "COMPLETED",
        )
        appendHistory(completed)
        preferences.edit().remove(KEY_ACTIVE).apply()
        return completed
    }

    // 前回プロセス終了時に残っていた進行中セッションを、最終チェックポイントまでの時間でINTERRUPTEDとして履歴に追加し、
    // 進行中データを削除して返す。残っていなければnullを返す。
    @Synchronized
    fun recoverInterruptedSession(): StoredSession? {
        val active = readActiveSession() ?: return null
        val durationMillis = (
            active.lastCheckpointElapsedRealtime - active.startedElapsedRealtime
        ).coerceAtLeast(0L)
        val interrupted = StoredSession(
            sessionId = active.sessionId,
            startedEpochMillis = active.startedEpochMillis,
            endedEpochMillis = active.lastCheckpointEpochMillis,
            durationMillis = durationMillis,
            endReason = "APP_PROCESS_INTERRUPTED",
            status = "INTERRUPTED",
        )
        appendHistory(interrupted)
        preferences.edit().remove(KEY_ACTIVE).commit()
        return interrupted
    }

    // 保存済み履歴をMap形式のリスト（新しい順）で返す。
    @Synchronized
    fun getHistory(): List<Map<String, Any?>> {
        return readHistory().map(StoredSession::toMap)
    }

    // 履歴のうちステータスがCOMPLETEDのセッションだけを返す。
    @Synchronized
    fun getCompletedSessions(): List<StoredSession> {
        return readHistory().filter { session ->
            session.status == "COMPLETED"
        }
    }

    // セッション履歴をSharedPreferencesから削除する（進行中セッションやコイン台帳は消さない）。
    @Synchronized
    fun clearHistory() {
        preferences.edit().remove(KEY_HISTORY).apply()
    }

    // 保存されている進行中セッションを読み込んで返す。未保存ならnull、解析失敗時は保存データを削除してnullを返す。
    private fun readActiveSession(): ActiveSession? {
        val raw = preferences.getString(KEY_ACTIVE, null) ?: return null
        return try {
            ActiveSession.fromJson(JSONObject(raw))
        } catch (_: Exception) {
            preferences.edit().remove(KEY_ACTIVE).apply()
            null
        }
    }

    // セッションを履歴の先頭に追加し、最大件数に切り詰めて同期保存（commit）する。
    private fun appendHistory(session: StoredSession) {
        val history = ArrayList(readHistory())
        history.add(0, session)
        val trimmed = history.take(MAX_HISTORY_COUNT)
        val array = JSONArray()
        trimmed.forEach { array.put(it.toJson()) }
        preferences.edit().putString(KEY_HISTORY, array.toString()).commit()
    }

    // 保存済み履歴のJSON配列をStoredSessionのリストに復元する。未保存または解析失敗時は空リストを返す。
    private fun readHistory(): List<StoredSession> {
        val raw = preferences.getString(KEY_HISTORY, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            buildList {
                for (index in 0 until array.length()) {
                    add(StoredSession.fromJson(array.getJSONObject(index)))
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    // 進行中セッションの開始時刻と最終チェックポイント時刻を保持するデータクラス。
    data class ActiveSession(
        val sessionId: String,
        val startedElapsedRealtime: Long,
        val startedEpochMillis: Long,
        val lastCheckpointElapsedRealtime: Long,
        val lastCheckpointEpochMillis: Long,
    ) {
        // 進行中セッションを保存用のJSONObjectに変換する。
        fun toJson(): JSONObject = JSONObject().apply {
            put("sessionId", sessionId)
            put("startedElapsedRealtime", startedElapsedRealtime)
            put("startedEpochMillis", startedEpochMillis)
            put("lastCheckpointElapsedRealtime", lastCheckpointElapsedRealtime)
            put("lastCheckpointEpochMillis", lastCheckpointEpochMillis)
        }

        // JSONから進行中セッションを復元するファクトリを持つcompanion object。
        companion object {
            // JSONObjectからActiveSessionを復元する。
            fun fromJson(json: JSONObject): ActiveSession = ActiveSession(
                sessionId = json.getString("sessionId"),
                startedElapsedRealtime = json.getLong("startedElapsedRealtime"),
                startedEpochMillis = json.getLong("startedEpochMillis"),
                lastCheckpointElapsedRealtime = json.getLong("lastCheckpointElapsedRealtime"),
                lastCheckpointEpochMillis = json.getLong("lastCheckpointEpochMillis"),
            )
        }
    }

    // 終了済みセッション（開始・終了時刻、継続時間、終了理由、ステータス）を表すデータクラス。
    data class StoredSession(
        val sessionId: String,
        val startedEpochMillis: Long,
        val endedEpochMillis: Long,
        val durationMillis: Long,
        val endReason: String,
        val status: String,
    ) {
        // 終了済みセッションを保存用のJSONObjectに変換する。
        fun toJson(): JSONObject = JSONObject().apply {
            put("sessionId", sessionId)
            put("startedEpochMillis", startedEpochMillis)
            put("endedEpochMillis", endedEpochMillis)
            put("durationMillis", durationMillis)
            put("endReason", endReason)
            put("status", status)
        }

        // 終了済みセッションをFlutterへ返すためのMapに変換する。
        fun toMap(): Map<String, Any?> = mapOf(
            "sessionId" to sessionId,
            "startedEpochMillis" to startedEpochMillis,
            "endedEpochMillis" to endedEpochMillis,
            "durationMillis" to durationMillis,
            "endReason" to endReason,
            "status" to status,
        )

        // JSONから終了済みセッションを復元するファクトリを持つcompanion object。
        companion object {
            // JSONObjectからStoredSessionを復元する。
            fun fromJson(json: JSONObject): StoredSession = StoredSession(
                sessionId = json.getString("sessionId"),
                startedEpochMillis = json.getLong("startedEpochMillis"),
                endedEpochMillis = json.getLong("endedEpochMillis"),
                durationMillis = json.getLong("durationMillis"),
                endReason = json.getString("endReason"),
                status = json.getString("status"),
            )
        }
    }
}
