package com.example.homebase__app

import android.os.SystemClock
import java.util.ArrayDeque

// 選択ビーコンの検出履歴から在室(近くにいる)状態を判定するトラッカー。
// 一定時間内に必要回数検出で在室、一定時間検出がなければ不在と判定する。
class BeaconPresenceTracker(
    private val entryWindowMillis: Long = 5_000L,
    private val requiredEntryDetections: Int = 2,
    private val exitTimeoutMillis: Long = 10_000L,
) {
    init {
        require(entryWindowMillis > 0L)
        require(requiredEntryDetections > 0)
        require(exitTimeoutMillis > 0L)
    }

    private val detectionTimes = ArrayDeque<Long>()

    private var present = false
    private var lastSeenElapsedRealtime: Long? = null
    private var lastSeenEpochMillis: Long? = null
    private var latestRssi: Int? = null
    private var latestTxPower: Int? = null

    // 検出履歴と在室状態・最新の検出情報をすべて初期化する。
    // 初期化前に在室だった場合はstateChanged=trueとなるPresenceUpdateを返す。
    @Synchronized
    fun reset(): PresenceUpdate {
        val changed = present

        detectionTimes.clear()
        present = false
        lastSeenElapsedRealtime = null
        lastSeenEpochMillis = null
        latestRssi = null
        latestTxPower = null

        return PresenceUpdate(
            stateChanged = changed,
            snapshot = createSnapshot(
                nowElapsedRealtime = SystemClock.elapsedRealtime(),
            ),
        )
    }

    // ビーコン検出を1件記録し、期限切れの検出を除去したうえで在室判定を更新する。
    // 未在室時に窓内の検出数が必要回数以上になれば在室に切り替え、結果をPresenceUpdateで返す。
    @Synchronized
    fun recordDetection(
        elapsedRealtime: Long,
        epochMillis: Long,
        rssi: Int,
        txPower: Int?,
    ): PresenceUpdate {
        require(elapsedRealtime >= 0L)

        lastSeenElapsedRealtime = elapsedRealtime
        lastSeenEpochMillis = epochMillis
        latestRssi = rssi
        latestTxPower = txPower

        detectionTimes.addLast(elapsedRealtime)
        removeExpiredDetections(elapsedRealtime)

        val wasPresent = present
        if (!present && detectionTimes.size >= requiredEntryDetections) {
            present = true
        }

        return PresenceUpdate(
            stateChanged = wasPresent != present,
            snapshot = createSnapshot(elapsedRealtime),
        )
    }

    // 現在時刻で在室状態を再評価する。在室中に最終検出から退出タイムアウト以上経過していれば不在に切り替える。
    // 定期チェックから呼ばれ、状態変化の有無とスナップショットを返す。
    @Synchronized
    fun evaluate(
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
    ): PresenceUpdate {
        require(nowElapsedRealtime >= 0L)

        removeExpiredDetections(nowElapsedRealtime)

        val wasPresent = present
        val lastSeen = lastSeenElapsedRealtime

        if (
            present &&
            (
                lastSeen == null ||
                    nowElapsedRealtime - lastSeen >= exitTimeoutMillis
            )
        ) {
            present = false
            detectionTimes.clear()
        }

        return PresenceUpdate(
            stateChanged = wasPresent != present,
            snapshot = createSnapshot(nowElapsedRealtime),
        )
    }

    // 現在時刻で再評価(evaluate)を行い、その結果のスナップショットのみを返す。
    @Synchronized
    fun snapshot(
        nowElapsedRealtime: Long = SystemClock.elapsedRealtime(),
    ): PresenceSnapshot {
        return evaluate(nowElapsedRealtime).snapshot
    }

    // 入室判定ウィンドウ(entryWindowMillis)より古い検出時刻をキューの先頭から取り除く。
    private fun removeExpiredDetections(nowElapsedRealtime: Long) {
        while (detectionTimes.isNotEmpty()) {
            val oldest = detectionTimes.first()
            if (nowElapsedRealtime - oldest <= entryWindowMillis) {
                break
            }
            detectionTimes.removeFirst()
        }
    }

    // 現在の在室状態・直近検出数・最新RSSI/TxPower・最終検出時刻と経過時間からPresenceSnapshotを生成して返す。
    private fun createSnapshot(
        nowElapsedRealtime: Long,
    ): PresenceSnapshot {
        val lastSeen = lastSeenElapsedRealtime
        val elapsedSinceLastSeen =
            if (lastSeen == null) {
                null
            } else {
                (nowElapsedRealtime - lastSeen).coerceAtLeast(0L)
            }

        return PresenceSnapshot(
            isPresent = present,
            recentDetectionCount = detectionTimes.size,
            latestRssi = latestRssi,
            latestTxPower = latestTxPower,
            lastSeenElapsedRealtime = lastSeen,
            lastSeenEpochMillis = lastSeenEpochMillis,
            elapsedSinceLastSeenMillis = elapsedSinceLastSeen,
        )
    }

    // 在室判定の結果(状態が変化したか＋スナップショット)をまとめるデータクラス。
    data class PresenceUpdate(
        val stateChanged: Boolean,
        val snapshot: PresenceSnapshot,
    )

    // ある時点の在室状態と最新検出情報を表すスナップショットのデータクラス。
    data class PresenceSnapshot(
        val isPresent: Boolean,
        val recentDetectionCount: Int,
        val latestRssi: Int?,
        val latestTxPower: Int?,
        val lastSeenElapsedRealtime: Long?,
        val lastSeenEpochMillis: Long?,
        val elapsedSinceLastSeenMillis: Long?,
    ) {
        // スナップショットをFlutterへ送るためのMapに変換して返す。
        fun toMap(): Map<String, Any?> {
            return mapOf(
                "isPresent" to isPresent,
                "recentDetectionCount" to recentDetectionCount,
                "latestRssi" to latestRssi,
                "latestTxPower" to latestTxPower,
                "lastSeenElapsedRealtime" to lastSeenElapsedRealtime,
                "lastSeenEpochMillis" to lastSeenEpochMillis,
                "elapsedSinceLastSeenMillis" to elapsedSinceLastSeenMillis,
            )
        }
    }
}