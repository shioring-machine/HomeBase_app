package com.example.homebase__app

import android.os.SystemClock
import android.util.Log

// ビーコン在圏と端末の伏せ置き状態を組み合わせてフォーカス（集中）の開始・終了を判定するクラス。
// セッションの保存はFocusSessionStore、コイン付与はFocusCoinLedgerに委譲する。
class FocusSessionTracker(
    private val sessionStore: FocusSessionStore,
    private val coinLedger: FocusCoinLedger,
) {
    // ログ出力用のタグを定義する。
    companion object {
        private const val TAG = "HomebaseFocus"
    }

    private val stateLock = Any()
    private var beaconPresent = false
    private var faceDownConfirmed = false
    private var beaconMonitoringActive = false
    private var orientationMonitoringActive = false
    private var focusActive = false
    private var focusStartedElapsedRealtime: Long? = null
    private var focusStartedEpochMillis: Long? = null
    private var lastFocusEndedElapsedRealtime: Long? = null
    private var lastFocusEndedEpochMillis: Long? = null
    private var lastFocusDurationMillis: Long? = null
    private var lastEndReason: EndReason? = null

    // 生成時に中断されたセッションを復旧し、完了セッションのうち未付与のものへコインを付与（照合）する。
    init {
        val recovered = sessionStore.recoverInterruptedSession()
        if (recovered != null) {
            lastFocusEndedEpochMillis = recovered.endedEpochMillis
            lastFocusDurationMillis = recovered.durationMillis
            lastEndReason = EndReason.APP_PROCESS_INTERRUPTED
            Log.w(
                TAG,
                "event=interruptedSessionRecovered," +
                    "sessionId=${recovered.sessionId}," +
                    "durationMs=${recovered.durationMillis}",
            )
        }
        val reconciliation = coinLedger.reconcileCompletedSessions(
            sessionStore.getCompletedSessions(),
        )
        if (reconciliation.awardedSessionCount > 0) {
            Log.i(
                TAG,
                "event=focusCoinLedgerReconciled," +
                    "awardedSessionCount=" +
                    "${reconciliation.awardedSessionCount}," +
                    "awardedCoins=${reconciliation.awardedCoins}," +
                    "balance=${reconciliation.balance}",
            )
        }
    }

    // ビーコン監視の稼働状態を更新する。監視停止時は在圏をfalseにし、集中中ならMONITORING_STOPPEDで終了する。
    // 結果をFocusUpdateで返す。
    fun updateBeaconMonitoring(
        isMonitoring: Boolean,
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
        nowEpochMillis: Long = System.currentTimeMillis(),
    ): FocusUpdate = synchronized(stateLock) {
        beaconMonitoringActive = isMonitoring
        if (!isMonitoring) {
            beaconPresent = false
            if (focusActive) {
                return@synchronized endFocusLocked(
                    nowElapsedRealtime,
                    nowEpochMillis,
                    EndReason.MONITORING_STOPPED,
                )
            }
        }
        unchangedUpdateLocked(nowElapsedRealtime, nowEpochMillis)
    }

    // 端末姿勢監視の稼働状態を更新する。監視停止時は伏せ置き確定をfalseにし、集中中ならMONITORING_STOPPEDで終了する。
    // 結果をFocusUpdateで返す。
    fun updateOrientationMonitoring(
        isMonitoring: Boolean,
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
        nowEpochMillis: Long = System.currentTimeMillis(),
    ): FocusUpdate = synchronized(stateLock) {
        orientationMonitoringActive = isMonitoring
        if (!isMonitoring) {
            faceDownConfirmed = false
            if (focusActive) {
                return@synchronized endFocusLocked(
                    nowElapsedRealtime,
                    nowEpochMillis,
                    EndReason.MONITORING_STOPPED,
                )
            }
        }
        unchangedUpdateLocked(nowElapsedRealtime, nowEpochMillis)
    }

    // ビーコン在圏状態を更新する。集中中に在圏から圏外になればBEACON_EXITEDで終了し、
    // それ以外は集中開始条件を評価した結果をFocusUpdateで返す。
    fun updateBeaconPresence(
        isPresent: Boolean,
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
        nowEpochMillis: Long = System.currentTimeMillis(),
    ): FocusUpdate = synchronized(stateLock) {
        val wasPresent = beaconPresent
        beaconPresent = isPresent
        if (focusActive && wasPresent && !isPresent) {
            return@synchronized endFocusLocked(
                nowElapsedRealtime,
                nowEpochMillis,
                EndReason.BEACON_EXITED,
            )
        }
        evaluateFocusStartLocked(nowElapsedRealtime, nowEpochMillis)
    }

    // 伏せ置き確定状態を更新する。集中中に伏せ置きが解除されればDEVICE_PICKED_UPで終了し、
    // それ以外は集中開始条件を評価した結果をFocusUpdateで返す。
    fun updateFaceDownConfirmed(
        isConfirmed: Boolean,
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
        nowEpochMillis: Long = System.currentTimeMillis(),
    ): FocusUpdate = synchronized(stateLock) {
        Log.i(
            TAG,
            "event=faceDownInputChanged," +
                "elapsedMs=$nowElapsedRealtime," +
                "confirmed=$isConfirmed," +
                "focusActive=$focusActive",
        )
        val wasConfirmed = faceDownConfirmed
        faceDownConfirmed = isConfirmed
        if (focusActive && wasConfirmed && !isConfirmed) {
            return@synchronized endFocusLocked(
                nowElapsedRealtime,
                nowEpochMillis,
                EndReason.DEVICE_PICKED_UP,
            )
        }
        evaluateFocusStartLocked(nowElapsedRealtime, nowEpochMillis)
    }

    // 全ての入力・監視状態をクリアし、集中中なら指定理由（既定はMONITORING_STOPPED）で終了する。
    // MainActivity.onDestroyから呼ばれる。
    fun reset(
        reason: EndReason = EndReason.MONITORING_STOPPED,
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
        nowEpochMillis: Long = System.currentTimeMillis(),
    ): FocusUpdate = synchronized(stateLock) {
        beaconPresent = false
        faceDownConfirmed = false
        beaconMonitoringActive = false
        orientationMonitoringActive = false
        if (focusActive) {
            return@synchronized endFocusLocked(
                nowElapsedRealtime,
                nowEpochMillis,
                reason,
            )
        }
        unchangedUpdateLocked(nowElapsedRealtime, nowEpochMillis)
    }

    // 現在の状態スナップショットをMapで返す。集中中なら進行中セッションのチェックポイントも更新する。
    fun getState(
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
        nowEpochMillis: Long = System.currentTimeMillis(),
    ): Map<String, Any?> = synchronized(stateLock) {
        if (focusActive) {
            sessionStore.checkpointActiveSession(nowElapsedRealtime, nowEpochMillis)
        }
        createSnapshotLocked(nowElapsedRealtime).toMap()
    }

    // 保存済みのフォーカスセッション履歴をMapのリストで返す。
    fun getHistory(): List<Map<String, Any?>> = sessionStore.getHistory()

    // フォーカスセッション履歴を削除する。
    fun clearHistory() {
        sessionStore.clearHistory()
    }

    // 完了セッションの未付与コインを照合・付与した上で、現在のコイン残高を返す。
    fun getCoinBalance(): Long {
        coinLedger.reconcileCompletedSessions(
            sessionStore.getCompletedSessions(),
        )
        return coinLedger.getBalance()
    }

    // コイン台帳の取引一覧をMapのリストで返す。
    fun getCoinTransactions(): List<Map<String, Any?>> {
        return coinLedger.getTransactions()
    }

    // （ロック保持中に呼ぶ）未集中で、両監視が稼働中・ビーコン在圏・伏せ置き確定をすべて満たせば集中を開始し、
    // セッションを保存してFOCUS_STARTEDのFocusUpdateを返す。条件不成立なら変化なしの結果を返す。
    private fun evaluateFocusStartLocked(
        nowElapsedRealtime: Long,
        nowEpochMillis: Long,
    ): FocusUpdate {
        if (
            !focusActive &&
            beaconMonitoringActive &&
            orientationMonitoringActive &&
            beaconPresent &&
            faceDownConfirmed
        ) {
            focusActive = true
            focusStartedElapsedRealtime = nowElapsedRealtime
            focusStartedEpochMillis = nowEpochMillis
            lastEndReason = null
            sessionStore.beginSession(nowElapsedRealtime, nowEpochMillis)
            Log.i(
                TAG,
                "event=focusStarted,elapsedMs=$nowElapsedRealtime," +
                    "epochMs=$nowEpochMillis",
            )
            return FocusUpdate(
                true,
                Transition.FOCUS_STARTED,
                createSnapshotLocked(nowElapsedRealtime),
            )
        }
        return unchangedUpdateLocked(nowElapsedRealtime, nowEpochMillis)
    }

    // （ロック保持中に呼ぶ）集中を終了し、継続時間・終了理由を記録してセッションを完了保存し、コインを付与する。
    // FOCUS_ENDEDのFocusUpdateを返す。
    private fun endFocusLocked(
        nowElapsedRealtime: Long,
        nowEpochMillis: Long,
        reason: EndReason,
    ): FocusUpdate {
        val started = focusStartedElapsedRealtime
        val durationMillis = if (started == null) {
            0L
        } else {
            (nowElapsedRealtime - started).coerceAtLeast(0L)
        }
        focusActive = false
        lastFocusEndedElapsedRealtime = nowElapsedRealtime
        lastFocusEndedEpochMillis = nowEpochMillis
        lastFocusDurationMillis = durationMillis
        lastEndReason = reason
        focusStartedElapsedRealtime = null
        focusStartedEpochMillis = null
        val completedSession = sessionStore.completeActiveSession(
            nowElapsedRealtime,
            nowEpochMillis,
            reason.name,
        )
        if (completedSession != null) {
            val coinAward = coinLedger.awardCompletedSession(
                sessionId = completedSession.sessionId,
                durationMillis = completedSession.durationMillis,
                createdEpochMillis = completedSession.endedEpochMillis,
            )
            Log.i(
                TAG,
                "event=focusCoinAwardProcessed," +
                    "sessionId=${completedSession.sessionId}," +
                    "awarded=${coinAward.awarded}," +
                    "awardedCoins=${coinAward.awardedCoins}," +
                    "balance=${coinAward.balance}",
            )
        }
        Log.i(
            TAG,
            "event=focusEnded,elapsedMs=$nowElapsedRealtime," +
                "epochMs=$nowEpochMillis,durationMs=$durationMillis," +
                "reason=${reason.name}",
        )
        return FocusUpdate(
            true,
            Transition.FOCUS_ENDED,
            createSnapshotLocked(nowElapsedRealtime),
        )
    }

    // （ロック保持中に呼ぶ）状態変化なしのFocusUpdateを返す。集中中なら進行中セッションのチェックポイントを更新する。
    private fun unchangedUpdateLocked(
        nowElapsedRealtime: Long,
        nowEpochMillis: Long,
    ): FocusUpdate {
        if (focusActive) {
            sessionStore.checkpointActiveSession(nowElapsedRealtime, nowEpochMillis)
        }
        return FocusUpdate(
            false,
            Transition.NONE,
            createSnapshotLocked(nowElapsedRealtime),
        )
    }

    // （ロック保持中に呼ぶ）現在の状態と、集中中なら現在の継続時間を含むFocusSnapshotを作成して返す。
    private fun createSnapshotLocked(nowElapsedRealtime: Long): FocusSnapshot {
        val started = focusStartedElapsedRealtime
        val currentDuration = if (!focusActive || started == null) {
            null
        } else {
            (nowElapsedRealtime - started).coerceAtLeast(0L)
        }
        return FocusSnapshot(
            focusActive,
            beaconPresent,
            faceDownConfirmed,
            beaconMonitoringActive,
            orientationMonitoringActive,
            focusStartedElapsedRealtime,
            focusStartedEpochMillis,
            currentDuration,
            lastFocusEndedElapsedRealtime,
            lastFocusEndedEpochMillis,
            lastFocusDurationMillis,
            lastEndReason?.name,
        )
    }

    // 集中終了の理由（ビーコン圏外、端末の持ち上げ、監視停止、アプリプロセス中断）。
    enum class EndReason {
        BEACON_EXITED,
        DEVICE_PICKED_UP,
        MONITORING_STOPPED,
        APP_PROCESS_INTERRUPTED,
    }

    // 状態更新で発生した遷移の種類（なし、集中開始、集中終了）。
    enum class Transition {
        NONE,
        FOCUS_STARTED,
        FOCUS_ENDED,
    }

    // 状態更新の結果（状態変化の有無・遷移・スナップショット）を表す。
    data class FocusUpdate(
        val stateChanged: Boolean,
        val transition: Transition,
        val snapshot: FocusSnapshot,
    )

    // ある時点のフォーカス判定状態をまとめたスナップショット。
    data class FocusSnapshot(
        val isFocusActive: Boolean,
        val isBeaconPresent: Boolean,
        val isFaceDownConfirmed: Boolean,
        val isBeaconMonitoringActive: Boolean,
        val isOrientationMonitoringActive: Boolean,
        val focusStartedElapsedRealtime: Long?,
        val focusStartedEpochMillis: Long?,
        val currentFocusDurationMillis: Long?,
        val lastFocusEndedElapsedRealtime: Long?,
        val lastFocusEndedEpochMillis: Long?,
        val lastFocusDurationMillis: Long?,
        val lastEndReason: String?,
    ) {
        // スナップショットをFlutterへ送るためのMapに変換する。
        fun toMap(): Map<String, Any?> = mapOf(
            "isFocusActive" to isFocusActive,
            "isBeaconPresent" to isBeaconPresent,
            "isFaceDownConfirmed" to isFaceDownConfirmed,
            "isBeaconMonitoringActive" to isBeaconMonitoringActive,
            "isOrientationMonitoringActive" to isOrientationMonitoringActive,
            "focusStartedElapsedRealtime" to focusStartedElapsedRealtime,
            "focusStartedEpochMillis" to focusStartedEpochMillis,
            "currentFocusDurationMillis" to currentFocusDurationMillis,
            "lastFocusEndedElapsedRealtime" to lastFocusEndedElapsedRealtime,
            "lastFocusEndedEpochMillis" to lastFocusEndedEpochMillis,
            "lastFocusDurationMillis" to lastFocusDurationMillis,
            "lastEndReason" to lastEndReason,
        )
    }
}
