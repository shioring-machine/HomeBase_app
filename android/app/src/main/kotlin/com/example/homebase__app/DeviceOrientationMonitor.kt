package com.example.homebase__app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import android.util.Log
import java.util.Locale
import kotlin.math.sqrt

// 重力センサーで端末の向きを監視し、画面を下にした伏せ置き状態を判定するクラス。
// 伏せ置き確定・解除や監視状態の変化をコールバックとDeviceOrientationEventBridgeで通知する。
class DeviceOrientationMonitor(
    context: Context,
    private val onFaceDownConfirmedChanged:
        (
            isConfirmed: Boolean,
            elapsedRealtime: Long,
            epochMillis: Long,
        ) -> Unit,
    private val onMonitoringChanged:
        (
            isMonitoring: Boolean,
            elapsedRealtime: Long,
            epochMillis: Long,
        ) -> Unit,
) : SensorEventListener {
    // 重力の有効範囲・伏せ置き判定スコア・確定/解除までの時間・通知間隔などの定数を保持するcompanion object。
    companion object {
        private const val TAG = "HomebaseOrientation"

        private const val MIN_VALID_GRAVITY = 8.0f
        private const val MAX_VALID_GRAVITY = 11.5f

        private const val FACE_DOWN_ENTRY_SCORE = 0.75f
        private const val FACE_DOWN_EXIT_SCORE = 0.65f

        private const val FACE_DOWN_CONFIRM_DURATION_MILLIS =
            2_000L

        private const val FACE_DOWN_RELEASE_DURATION_MILLIS =
            1_000L

        private const val INVALID_GRAVITY_RELEASE_DURATION_MILLIS =
            2_000L

        private const val FLUTTER_EMISSION_INTERVAL_NANOS =
            100_000_000L

        private const val DIAGNOSTIC_LOG_INTERVAL_NANOS =
            500_000_000L
    }

    private val sensorManager =
        context.applicationContext.getSystemService(
            SensorManager::class.java,
        )

    private val gravitySensor =
        sensorManager?.getDefaultSensor(
            Sensor.TYPE_GRAVITY,
        )

    private val stateLock = Any()

    @Volatile
    private var monitoring = false

    private var lastFlutterEmissionTimestampNanos = 0L
    private var lastDiagnosticLogTimestampNanos = 0L

    private var faceDownCandidateSinceElapsedRealtime: Long? =
        null

    private var faceDownConfirmedSinceElapsedRealtime: Long? =
        null

    private var faceDownExitCandidateSinceElapsedRealtime: Long? =
        null

    private var invalidGravitySinceElapsedRealtime: Long? =
        null

    private var faceDownConfirmed = false

    private var latestSnapshot =
        OrientationSnapshot.initial(
            sensorAvailable = gravitySensor != null,
        )

    // 重力センサーが端末で利用可能かどうかを返す。
    fun isSensorAvailable(): Boolean {
        return gravitySensor != null
    }

    // 向きの監視中かどうかを返す。
    fun isMonitoring(): Boolean {
        return monitoring
    }

    // 重力センサーのリスナー登録を行い向きの監視を開始する。センサー管理/重力センサーが無い、
    // 登録失敗の場合は対応するStartResultを返し、成功時は監視開始を通知してStartedを返す。
    fun start(): StartResult {
        if (monitoring) {
            return StartResult.AlreadyRunning
        }

        val manager =
            sensorManager
                ?: return StartResult.SensorManagerUnavailable

        val sensor =
            gravitySensor
                ?: return StartResult.GravitySensorUnavailable

        resetStateMachine()

        synchronized(stateLock) {
            latestSnapshot =
                OrientationSnapshot.initial(
                    sensorAvailable = true,
                ).copy(
                    isMonitoring = true,
                    sensorName = sensor.name,
                    sensorVendor = sensor.vendor,
                )
        }

        val registered =
            manager.registerListener(
                this,
                sensor,
                SensorManager.SENSOR_DELAY_GAME,
            )

        if (!registered) {
            synchronized(stateLock) {
                latestSnapshot =
                    latestSnapshot.copy(
                        isMonitoring = false,
                    )
            }

            return StartResult.RegistrationFailed
        }

        monitoring = true

        onMonitoringChanged(
            true,
            SystemClock.elapsedRealtime(),
            System.currentTimeMillis(),
        )

        Log.i(
            TAG,
            "event=monitoringStarted," +
                "sensorName=${sensor.name}," +
                "sensorVendor=${sensor.vendor}," +
                "sensorVersion=${sensor.version}," +
                "maximumRange=${sensor.maximumRange}," +
                "resolution=${sensor.resolution}," +
                "entryScore=$FACE_DOWN_ENTRY_SCORE," +
                "exitScore=$FACE_DOWN_EXIT_SCORE," +
                "confirmDurationMs=" +
                FACE_DOWN_CONFIRM_DURATION_MILLIS +
                ",releaseDurationMs=" +
                FACE_DOWN_RELEASE_DURATION_MILLIS,
        )

        emitLatestSnapshot(
            eventType = "deviceOrientationMonitoringChanged",
        )

        return StartResult.Started
    }

    // 向きの監視を停止する。リスナー登録を解除し、監視停止(伏せ置き確定中なら解除も)を通知して
    // 状態マシンとスナップショットをリセットし、Flutterへ状態を送信する。
    fun stop() {
        if (!monitoring) {
            return
        }

        sensorManager?.unregisterListener(this)

        monitoring = false

        Log.i(
            TAG,
            "event=monitoringStopped," +
                "elapsedMs=${SystemClock.elapsedRealtime()}",
        )
        val nowElapsedRealtime =
            SystemClock.elapsedRealtime()

        val nowEpochMillis =
            System.currentTimeMillis()

        onMonitoringChanged(
            false,
            nowElapsedRealtime,
            nowEpochMillis,
        )

        if (faceDownConfirmed) {
            onFaceDownConfirmedChanged(
                false,
                nowElapsedRealtime,
                nowEpochMillis,
            )
        }
        
        resetStateMachine()

        synchronized(stateLock) {
            latestSnapshot =
                latestSnapshot.copy(
                    isMonitoring = false,
                    isGravityValid = false,
                    faceDownScore = null,
                    isFaceDownCandidate = false,
                    isFaceDownConfirmed = false,
                    candidateSinceElapsedRealtime = null,
                    confirmedSinceElapsedRealtime = null,
                    exitCandidateSinceElapsedRealtime = null,
                    invalidGravitySinceElapsedRealtime = null,
                    elapsedFaceDownMillis = null,
                )
        }

        emitLatestSnapshot(
            eventType = "deviceOrientationMonitoringChanged",
        )
    }

    // 最新スナップショットに監視中フラグ・センサー有無・伏せ置き経過時間を反映したMapを返す。
    fun getState(): Map<String, Any?> {
        val nowElapsedRealtime =
            SystemClock.elapsedRealtime()

        val snapshot =
            synchronized(stateLock) {
                latestSnapshot.copy(
                    isMonitoring = monitoring,
                    sensorAvailable = gravitySensor != null,
                    elapsedFaceDownMillis =
                        calculateElapsedFaceDownMillis(
                            nowElapsedRealtime,
                        ),
                )
            }

        return snapshot.toMap()
    }

    // 重力センサーの値が更新されたときに呼ばれる。重力の大きさと伏せ置きスコア(-z/大きさ)を計算し、
    // 伏せ置き状態を更新してスナップショットを保存、診断ログとFlutterへのイベントを間引いて出力する。
    override fun onSensorChanged(event: SensorEvent?) {
        if (!monitoring || event == null) {
            return
        }

        if (event.sensor.type != Sensor.TYPE_GRAVITY) {
            return
        }

        if (event.values.size < 3) {
            return
        }

        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]

        val magnitude =
            sqrt(
                x * x +
                    y * y +
                    z * z,
            )

        val nowElapsedRealtime =
            SystemClock.elapsedRealtime()

        val isGravityValid =
            magnitude in
                MIN_VALID_GRAVITY..MAX_VALID_GRAVITY

        val faceDownScore =
            if (isGravityValid) {
                (-z / magnitude).coerceIn(
                    -1.0f,
                    1.0f,
                )
            } else {
                null
            }

        updateFaceDownState(
            nowElapsedRealtime = nowElapsedRealtime,
            isGravityValid = isGravityValid,
            faceDownScore = faceDownScore,
        )

        val isFaceDownCandidate =
            isGravityValid &&
                faceDownScore != null &&
                faceDownScore >= FACE_DOWN_ENTRY_SCORE

        val snapshot =
            OrientationSnapshot(
                isMonitoring = true,
                sensorAvailable = true,
                sensorName = event.sensor.name,
                sensorVendor = event.sensor.vendor,
                x = x,
                y = y,
                z = z,
                magnitude = magnitude,
                isGravityValid = isGravityValid,
                faceDownScore = faceDownScore,
                isFaceDownCandidate =
                    isFaceDownCandidate,
                isFaceDownConfirmed =
                    faceDownConfirmed,
                faceDownEntryScore =
                    FACE_DOWN_ENTRY_SCORE,
                faceDownExitScore =
                    FACE_DOWN_EXIT_SCORE,
                candidateSinceElapsedRealtime =
                    faceDownCandidateSinceElapsedRealtime,
                confirmedSinceElapsedRealtime =
                    faceDownConfirmedSinceElapsedRealtime,
                exitCandidateSinceElapsedRealtime =
                    faceDownExitCandidateSinceElapsedRealtime,
                invalidGravitySinceElapsedRealtime =
                    invalidGravitySinceElapsedRealtime,
                elapsedFaceDownMillis =
                    calculateElapsedFaceDownMillis(
                        nowElapsedRealtime,
                    ),
                accuracy = event.accuracy,
                sensorTimestampNanos = event.timestamp,
                observedElapsedRealtime =
                    nowElapsedRealtime,
            )

        synchronized(stateLock) {
            latestSnapshot = snapshot
        }

        emitDiagnosticLogIfDue(
            eventTimestampNanos = event.timestamp,
            snapshot = snapshot,
        )

        emitFlutterEventIfDue(
            eventTimestampNanos = event.timestamp,
            snapshot = snapshot,
        )
    }

    // センサー精度が変化したときに呼ばれ、監視中であればスナップショットの精度を更新する。
    override fun onAccuracyChanged(
        sensor: Sensor?,
        accuracy: Int,
    ) {
        if (!monitoring) {
            return
        }

        synchronized(stateLock) {
            latestSnapshot =
                latestSnapshot.copy(
                    accuracy = accuracy,
                )
        }
    }

    // 1回のセンサー値から伏せ置き状態マシンを更新する。重力が無効なら無効時処理を行い、
    // 有効なら確定前/確定後に応じた状態更新を呼び分ける。
    private fun updateFaceDownState(
        nowElapsedRealtime: Long,
        isGravityValid: Boolean,
        faceDownScore: Float?,
    ) {
        if (!isGravityValid || faceDownScore == null) {
            handleInvalidGravity(
                nowElapsedRealtime,
            )
            return
        }

        if (invalidGravitySinceElapsedRealtime != null) {
            Log.i(
                TAG,
                "event=gravityValidAgain," +
                    "elapsedMs=$nowElapsedRealtime," +
                    "score=" +
                    formatFloat(faceDownScore),
            )
        }

        invalidGravitySinceElapsedRealtime = null

        if (!faceDownConfirmed) {
            updateNotConfirmedState(
                nowElapsedRealtime = nowElapsedRealtime,
                faceDownScore = faceDownScore,
            )
        } else {
            updateConfirmedState(
                nowElapsedRealtime = nowElapsedRealtime,
                faceDownScore = faceDownScore,
            )
        }
    }

    // 伏せ置き未確定時の状態更新。スコアが入り口しきい値以上の状態が確定時間続いたら伏せ置きを確定し、
    // onFaceDownConfirmedChanged(true)を通知する。しきい値未満なら候補を取り消す。
    private fun updateNotConfirmedState(
        nowElapsedRealtime: Long,
        faceDownScore: Float,
    ) {
        faceDownExitCandidateSinceElapsedRealtime = null

        if (faceDownScore < FACE_DOWN_ENTRY_SCORE) {
            if (
                faceDownCandidateSinceElapsedRealtime != null
            ) {
                Log.i(
                    TAG,
                    "event=faceDownCandidateCancelled," +
                        "elapsedMs=$nowElapsedRealtime," +
                        "score=" +
                        formatFloat(faceDownScore),
                )
            }

            faceDownCandidateSinceElapsedRealtime = null
            return
        }

        val candidateSince =
            faceDownCandidateSinceElapsedRealtime

        if (candidateSince == null) {
            faceDownCandidateSinceElapsedRealtime =
                nowElapsedRealtime

            Log.i(
                TAG,
                "event=faceDownCandidateStarted," +
                    "elapsedMs=$nowElapsedRealtime," +
                    "score=" +
                    formatFloat(faceDownScore),
            )

            return
        }

        if (
            nowElapsedRealtime -
                candidateSince >=
            FACE_DOWN_CONFIRM_DURATION_MILLIS
        ) {
            faceDownConfirmed = true
            
            onFaceDownConfirmedChanged(
                true,
                nowElapsedRealtime,
                System.currentTimeMillis(),
            )

            faceDownConfirmedSinceElapsedRealtime =
                nowElapsedRealtime

            faceDownExitCandidateSinceElapsedRealtime =
                null

            Log.i(
                TAG,
                "event=faceDownConfirmed," +
                    "elapsedMs=$nowElapsedRealtime," +
                    "candidateDurationMs=" +
                    (
                        nowElapsedRealtime -
                            candidateSince
                    ) +
                    ",score=" +
                    formatFloat(faceDownScore),
            )
        }
    }

    // 伏せ置き確定後の状態更新。スコアが解除しきい値未満の状態が解除時間続いたら伏せ置きを解除する。
    // しきい値以上に戻れば解除候補を取り消す。
    private fun updateConfirmedState(
        nowElapsedRealtime: Long,
        faceDownScore: Float,
    ) {
        if (faceDownScore >= FACE_DOWN_EXIT_SCORE) {
            if (
                faceDownExitCandidateSinceElapsedRealtime !=
                null
            ) {
                Log.i(
                    TAG,
                    "event=faceDownExitCandidateCancelled," +
                        "elapsedMs=$nowElapsedRealtime," +
                        "score=" +
                        formatFloat(faceDownScore),
                )
            }

            faceDownExitCandidateSinceElapsedRealtime =
                null

            return
        }

        val exitCandidateSince =
            faceDownExitCandidateSinceElapsedRealtime

        if (exitCandidateSince == null) {
            faceDownExitCandidateSinceElapsedRealtime =
                nowElapsedRealtime

            Log.i(
                TAG,
                "event=faceDownExitCandidateStarted," +
                    "elapsedMs=$nowElapsedRealtime," +
                    "score=" +
                    formatFloat(faceDownScore),
            )

            return
        }

        if (
            nowElapsedRealtime -
                exitCandidateSince >=
            FACE_DOWN_RELEASE_DURATION_MILLIS
        ) {
            releaseFaceDown(
                nowElapsedRealtime =
                    nowElapsedRealtime,
                reason = "orientation",
                score = faceDownScore,
            )
        }
    }

    // 重力が無効な値のときの処理。候補を取り消し、無効状態が一定時間続いた場合は確定中の伏せ置きを解除する。
    private fun handleInvalidGravity(
        nowElapsedRealtime: Long,
    ) {
        faceDownCandidateSinceElapsedRealtime = null
        faceDownExitCandidateSinceElapsedRealtime = null

        val invalidSince =
            invalidGravitySinceElapsedRealtime

        if (invalidSince == null) {
            invalidGravitySinceElapsedRealtime =
                nowElapsedRealtime

            Log.w(
                TAG,
                "event=gravityInvalid," +
                    "elapsedMs=$nowElapsedRealtime",
            )

            return
        }

        if (
            faceDownConfirmed &&
            nowElapsedRealtime -
                invalidSince >=
            INVALID_GRAVITY_RELEASE_DURATION_MILLIS
        ) {
            releaseFaceDown(
                nowElapsedRealtime =
                    nowElapsedRealtime,
                reason = "gravityInvalid",
                score = null,
            )
        }
    }

    // 伏せ置き確定状態を解除し、onFaceDownConfirmedChanged(false)を通知して関連する時刻をクリアし、
    // 解除理由と確定継続時間をログ出力する。
    private fun releaseFaceDown(
        nowElapsedRealtime: Long,
        reason: String,
        score: Float?,
    ) {
        val confirmedSince =
            faceDownConfirmedSinceElapsedRealtime

        val confirmedDuration =
            if (confirmedSince == null) {
                null
            } else {
                (
                    nowElapsedRealtime -
                        confirmedSince
                ).coerceAtLeast(0L)
            }

        faceDownConfirmed = false

        onFaceDownConfirmedChanged(
            false,
            nowElapsedRealtime,
            System.currentTimeMillis(),
        )
                
        faceDownCandidateSinceElapsedRealtime = null
        faceDownConfirmedSinceElapsedRealtime = null
        faceDownExitCandidateSinceElapsedRealtime = null

        Log.i(
            TAG,
            "event=faceDownReleased," +
                "elapsedMs=$nowElapsedRealtime," +
                "reason=$reason," +
                "confirmedDurationMs=" +
                (
                    confirmedDuration?.toString()
                        ?: "null"
                ) +
                ",score=" +
                (
                    score?.let(::formatFloat)
                        ?: "null"
                ),
        )
    }

    // 伏せ置き確定中であれば、確定時刻からの経過ミリ秒を返す(未確定ならnull)。
    private fun calculateElapsedFaceDownMillis(
        nowElapsedRealtime: Long,
    ): Long? {
        if (!faceDownConfirmed) {
            return null
        }

        val confirmedSince =
            faceDownConfirmedSinceElapsedRealtime
                ?: return null

        return (
            nowElapsedRealtime -
                confirmedSince
            ).coerceAtLeast(0L)
    }

    // 前回出力から一定間隔(DIAGNOSTIC_LOG_INTERVAL_NANOS)以上経過していれば、
    // スナップショットの内容を診断ログとして出力する。
    private fun emitDiagnosticLogIfDue(
        eventTimestampNanos: Long,
        snapshot: OrientationSnapshot,
    ) {
        if (
            lastDiagnosticLogTimestampNanos != 0L &&
            eventTimestampNanos -
                lastDiagnosticLogTimestampNanos <
            DIAGNOSTIC_LOG_INTERVAL_NANOS
        ) {
            return
        }

        lastDiagnosticLogTimestampNanos =
            eventTimestampNanos

        Log.i(
            TAG,
            String.format(
                Locale.US,
                "elapsedMs=%d," +
                    "x=%.6f,y=%.6f,z=%.6f," +
                    "magnitude=%.6f," +
                    "gravityValid=%s," +
                    "faceDownScore=%s," +
                    "candidate=%s," +
                    "confirmed=%s," +
                    "candidateElapsedMs=%s," +
                    "confirmedElapsedMs=%s," +
                    "exitCandidateElapsedMs=%s," +
                    "accuracy=%d",
                snapshot.observedElapsedRealtime
                    ?: 0L,
                snapshot.x ?: Float.NaN,
                snapshot.y ?: Float.NaN,
                snapshot.z ?: Float.NaN,
                snapshot.magnitude ?: Float.NaN,
                snapshot.isGravityValid.toString(),
                snapshot.faceDownScore?.let(
                    ::formatFloat
                ) ?: "null",
                snapshot.isFaceDownCandidate
                    .toString(),
                snapshot.isFaceDownConfirmed
                    .toString(),
                elapsedFrom(
                    since =
                        snapshot
                            .candidateSinceElapsedRealtime,
                    now =
                        snapshot
                            .observedElapsedRealtime,
                ),
                snapshot.elapsedFaceDownMillis
                    ?.toString()
                    ?: "null",
                elapsedFrom(
                    since =
                        snapshot
                            .exitCandidateSinceElapsedRealtime,
                    now =
                        snapshot
                            .observedElapsedRealtime,
                ),
                snapshot.accuracy ?: -1,
            ),
        )
    }

    // 前回送信から一定間隔(FLUTTER_EMISSION_INTERVAL_NANOS)以上経過していれば、
    // スナップショットをdeviceOrientationChangedイベントとしてFlutterへ送信する。
    private fun emitFlutterEventIfDue(
        eventTimestampNanos: Long,
        snapshot: OrientationSnapshot,
    ) {
        if (
            lastFlutterEmissionTimestampNanos != 0L &&
            eventTimestampNanos -
                lastFlutterEmissionTimestampNanos <
            FLUTTER_EMISSION_INTERVAL_NANOS
        ) {
            return
        }

        lastFlutterEmissionTimestampNanos =
            eventTimestampNanos

        DeviceOrientationEventBridge.emit(
            snapshot
                .toMap()
                .plus(
                    "eventType" to
                        "deviceOrientationChanged",
                ),
        )
    }

    // 現在の状態(getState)に指定のeventTypeを付けてFlutterへ送信する。
    private fun emitLatestSnapshot(
        eventType: String,
    ) {
        DeviceOrientationEventBridge.emit(
            getState().plus(
                "eventType" to eventType,
            ),
        )
    }

    // 伏せ置き判定の状態マシン(各候補/確定時刻・確定フラグ・送信/ログの最終時刻)を初期化する。
    private fun resetStateMachine() {
        lastFlutterEmissionTimestampNanos = 0L
        lastDiagnosticLogTimestampNanos = 0L

        faceDownCandidateSinceElapsedRealtime = null
        faceDownConfirmedSinceElapsedRealtime = null
        faceDownExitCandidateSinceElapsedRealtime = null
        invalidGravitySinceElapsedRealtime = null

        faceDownConfirmed = false
    }

    // sinceからnowまでの経過ミリ秒を文字列で返す。どちらかがnullなら"null"を返す。
    private fun elapsedFrom(
        since: Long?,
        now: Long?,
    ): String {
        if (since == null || now == null) {
            return "null"
        }

        return (
            now -
                since
            ).coerceAtLeast(0L).toString()
    }

    // Float値を小数点以下6桁の文字列(Locale.US)に整形して返す。
    private fun formatFloat(
        value: Float,
    ): String {
        return String.format(
            Locale.US,
            "%.6f",
            value,
        )
    }

    // ある時点の重力センサー値と伏せ置き判定状態を表すスナップショットのデータクラス。
    data class OrientationSnapshot(
        val isMonitoring: Boolean,
        val sensorAvailable: Boolean,
        val sensorName: String?,
        val sensorVendor: String?,
        val x: Float?,
        val y: Float?,
        val z: Float?,
        val magnitude: Float?,
        val isGravityValid: Boolean,
        val faceDownScore: Float?,
        val isFaceDownCandidate: Boolean,
        val isFaceDownConfirmed: Boolean,
        val faceDownEntryScore: Float,
        val faceDownExitScore: Float,
        val candidateSinceElapsedRealtime: Long?,
        val confirmedSinceElapsedRealtime: Long?,
        val exitCandidateSinceElapsedRealtime: Long?,
        val invalidGravitySinceElapsedRealtime: Long?,
        val elapsedFaceDownMillis: Long?,
        val accuracy: Int?,
        val sensorTimestampNanos: Long?,
        val observedElapsedRealtime: Long?,
    ) {
        // スナップショットをFlutterへ送るためのMapに変換して返す。
        fun toMap(): Map<String, Any?> {
            return mapOf(
                "isMonitoring" to isMonitoring,
                "sensorAvailable" to sensorAvailable,
                "sensorName" to sensorName,
                "sensorVendor" to sensorVendor,
                "x" to x,
                "y" to y,
                "z" to z,
                "magnitude" to magnitude,
                "isGravityValid" to isGravityValid,
                "faceDownScore" to faceDownScore,
                "isFaceDownCandidate" to
                    isFaceDownCandidate,
                "isFaceDownConfirmed" to
                    isFaceDownConfirmed,
                "faceDownEntryScore" to
                    faceDownEntryScore,
                "faceDownExitScore" to
                    faceDownExitScore,
                "candidateSinceElapsedRealtime" to
                    candidateSinceElapsedRealtime,
                "confirmedSinceElapsedRealtime" to
                    confirmedSinceElapsedRealtime,
                "exitCandidateSinceElapsedRealtime" to
                    exitCandidateSinceElapsedRealtime,
                "invalidGravitySinceElapsedRealtime" to
                    invalidGravitySinceElapsedRealtime,
                "elapsedFaceDownMillis" to
                    elapsedFaceDownMillis,
                "accuracy" to accuracy,
                "sensorTimestampNanos" to
                    sensorTimestampNanos,
                "observedElapsedRealtime" to
                    observedElapsedRealtime,
            )
        }

        // 初期状態のスナップショットを生成するファクトリ関数を持つcompanion object。
        companion object {
            // センサー値や判定状態が未設定の初期スナップショットを生成して返す。
            fun initial(
                sensorAvailable: Boolean,
            ): OrientationSnapshot {
                return OrientationSnapshot(
                    isMonitoring = false,
                    sensorAvailable = sensorAvailable,
                    sensorName = null,
                    sensorVendor = null,
                    x = null,
                    y = null,
                    z = null,
                    magnitude = null,
                    isGravityValid = false,
                    faceDownScore = null,
                    isFaceDownCandidate = false,
                    isFaceDownConfirmed = false,
                    faceDownEntryScore =
                        FACE_DOWN_ENTRY_SCORE,
                    faceDownExitScore =
                        FACE_DOWN_EXIT_SCORE,
                    candidateSinceElapsedRealtime =
                        null,
                    confirmedSinceElapsedRealtime =
                        null,
                    exitCandidateSinceElapsedRealtime =
                        null,
                    invalidGravitySinceElapsedRealtime =
                        null,
                    elapsedFaceDownMillis = null,
                    accuracy = null,
                    sensorTimestampNanos = null,
                    observedElapsedRealtime = null,
                )
            }
        }
    }

    // 向きの監視開始処理の結果を表すsealedクラス。
    sealed class StartResult {
        // 監視を開始できたことを表す。
        data object Started : StartResult()

        // 既に監視中であることを表す。
        data object AlreadyRunning : StartResult()

        // SensorManagerを取得できなかったことを表す。
        data object SensorManagerUnavailable :
            StartResult()

        // 重力センサーが利用できないことを表す。
        data object GravitySensorUnavailable :
            StartResult()

        // センサーリスナーの登録に失敗したことを表す。
        data object RegistrationFailed :
            StartResult()
    }
}