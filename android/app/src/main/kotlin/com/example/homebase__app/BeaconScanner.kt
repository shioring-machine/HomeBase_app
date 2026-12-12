package com.example.homebase__app

import android.annotation.SuppressLint
import android.bluetooth.BluetoothManager
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import java.util.concurrent.ConcurrentHashMap

// BLEスキャンでiBeaconを検出し、候補ビーコンの発見(ディスカバリー)と
// 選択ビーコンの在室監視を行うクラス。状態変化はコールバックとBeaconEventBridgeで通知する。
class BeaconScanner(
    private val context: Context,
    private val onPresenceChanged:
        (
            isPresent: Boolean,
            elapsedRealtime: Long,
            epochMillis: Long,
        ) -> Unit,
    private val onMonitoringChanged:
        (
            isMonitoring: Boolean,
            elapsedRealtime: Long,
            epochMillis: Long,
        ) -> Unit,
) {
    private val applicationContext = context.applicationContext

    private val bluetoothManager =
        applicationContext.getSystemService(
            BluetoothManager::class.java,
        )

    private val detectedBeacons =
        ConcurrentHashMap<String, DetectedBeacon>()

    private val mainHandler = Handler(Looper.getMainLooper())

    private val presenceTracker = BeaconPresenceTracker(
        entryWindowMillis = ENTRY_WINDOW_MILLIS,
        requiredEntryDetections = REQUIRED_ENTRY_DETECTIONS,
        exitTimeoutMillis = EXIT_TIMEOUT_MILLIS,
    )

    // ログタグや在室判定のしきい値・チェック間隔などの定数を保持するcompanion object。
    companion object {
        private const val TAG = "HomebaseBeacon"

        private const val ENTRY_WINDOW_MILLIS = 15_000L
        private const val REQUIRED_ENTRY_DETECTIONS = 2
        private const val EXIT_TIMEOUT_MILLIS = 30_000L
        private const val PRESENCE_CHECK_INTERVAL_MILLIS = 1_000L
    }

    @Volatile
    private var scannerRunning = false

    @Volatile
    private var discoveryActive = false

    @Volatile
    private var presenceMonitoringActive = false

    private val presenceCheckRunnable =
        object : Runnable {
            // 在室監視中に一定間隔(PRESENCE_CHECK_INTERVAL_MILLIS)で呼ばれ、在室状態を再評価する。
            // 状態が変化していれば通知し、自身を再スケジュールする。
            override fun run() {
                if (!presenceMonitoringActive) {
                    return
                }

                val update = presenceTracker.evaluate()

                if (update.stateChanged) {
                    emitPresenceUpdate(
                        update = update,
                        selectedBeacon =
                            BeaconPreferences.getSelectedBeacon(
                                applicationContext,
                            ),
                    )
                }

                mainHandler.postDelayed(
                    this,
                    PRESENCE_CHECK_INTERVAL_MILLIS,
                )
            }
        }

    private val scanCallback =
        object : ScanCallback() {
            // BLEスキャン結果を1件受け取ったときにAndroidから呼ばれ、結果の処理を委譲する。
            override fun onScanResult(
                callbackType: Int,
                result: ScanResult,
            ) {
                handleScanResult(result)
            }

            // バッチでまとめて届いたスキャン結果を1件ずつ処理する。
            override fun onBatchScanResults(
                results: MutableList<ScanResult>,
            ) {
                results.forEach(::handleScanResult)
            }

            // BLEスキャン失敗時に呼ばれ、全スキャン状態を停止扱いにして監視・在室をfalseで通知し、
            // 失敗イベントとスキャン状態変更イベントをFlutterへ送信する。
            override fun onScanFailed(errorCode: Int) {
                val message = scanErrorMessage(errorCode)

                Log.e(
                    TAG,
                    "BLE scan failed: " +
                        "errorCode=$errorCode, " +
                        "message=$message",
                )

                scannerRunning = false
                discoveryActive = false
                presenceMonitoringActive = false
                val nowElapsedRealtime =
                    SystemClock.elapsedRealtime()

                val nowEpochMillis =
                    System.currentTimeMillis()

                onMonitoringChanged(
                    false,
                    nowElapsedRealtime,
                    nowEpochMillis,
                )

                onPresenceChanged(
                    false,
                    nowElapsedRealtime,
                    nowEpochMillis,
                )

                mainHandler.removeCallbacks(presenceCheckRunnable)

                BeaconEventBridge.emit(
                    mapOf(
                        "eventType" to "beaconScanFailed",
                        "errorCode" to errorCode,
                        "message" to message,
                    ),
                )

                BeaconEventBridge.emit(
                    mapOf(
                        "eventType" to "beaconScanStateChanged",
                        "isScanning" to false,
                        "isDiscoveryActive" to false,
                        "isPresenceMonitoringActive" to false,
                    ),
                )
            }
        }

    // BLEスキャナーが動作中かどうかを返す。
    fun isScanning(): Boolean {
        return scannerRunning
    }

    // ビーコン候補のディスカバリーが有効かどうかを返す。
    fun isDiscoveryActive(): Boolean {
        return discoveryActive
    }

    // 選択ビーコンの在室監視が有効かどうかを返す。
    fun isPresenceMonitoringActive(): Boolean {
        return presenceMonitoringActive
    }

    // ビーコン候補のディスカバリーを開始し、必要ならBLEスキャナーを起動する。
    // スキャナー起動に失敗した場合はディスカバリーを無効に戻し、開始結果を返す。
    @SuppressLint("MissingPermission")
    fun startDiscovery(): StartResult {
        if (discoveryActive) {
            return StartResult.AlreadyRunning
        }

        discoveryActive = true

        val startResult = ensureScannerStarted()
        if (
            startResult !is StartResult.Started &&
            startResult !is StartResult.AlreadyRunning
        ) {
            discoveryActive = false
        }

        emitScanState()
        return startResult
    }

    // ディスカバリーを停止し、他に利用者がいなければBLEスキャナーも停止してスキャン状態を通知する。
    @SuppressLint("MissingPermission")
    fun stopDiscovery() {
        if (!discoveryActive) {
            Log.d(
                TAG,
                "stopDiscovery() called while discovery was already inactive.",
            )
            return
        }

        discoveryActive = false
        stopScannerIfUnused()
        emitScanState()
    }

    // 選択ビーコンの在室監視を開始する。選択ビーコンが未設定ならNoSelectedBeaconを返す。
    // トラッカーを初期化してスキャナーを起動し、定期チェックを開始して現在状態を通知する。
    @SuppressLint("MissingPermission")
    fun startPresenceMonitoring(): PresenceMonitoringStartResult {
        if (presenceMonitoringActive) {
            return PresenceMonitoringStartResult.AlreadyRunning
        }

        val selectedBeacon =
            BeaconPreferences.getSelectedBeacon(
                applicationContext,
            )
                ?: return PresenceMonitoringStartResult.NoSelectedBeacon

        presenceTracker.reset()
        presenceMonitoringActive = true
        
        onMonitoringChanged(
            true,
            SystemClock.elapsedRealtime(),
            System.currentTimeMillis(),
        )

        val startResult = ensureScannerStarted()
        if (
            startResult !is StartResult.Started &&
            startResult !is StartResult.AlreadyRunning
        ) {
            presenceMonitoringActive = false
            onMonitoringChanged(
                false,
                SystemClock.elapsedRealtime(),
                System.currentTimeMillis(),
            )
            return PresenceMonitoringStartResult.ScannerStartFailed(
                startResult = startResult,
            )
        }

        mainHandler.removeCallbacks(presenceCheckRunnable)
        mainHandler.post(presenceCheckRunnable)

        emitPresenceSnapshot(selectedBeacon)
        emitScanState()

        return PresenceMonitoringStartResult.Started
    }

    // 在室監視を停止し、監視中・在室をfalseで通知して定期チェックとトラッカーをリセットする。
    // 不要になればBLEスキャナーも停止してスキャン状態を通知する。
    @SuppressLint("MissingPermission")
    fun stopPresenceMonitoring() {
        if (!presenceMonitoringActive) {
            Log.d(
                TAG,
                "stopPresenceMonitoring() called while monitoring was already inactive.",
            )
            return
        }

        presenceMonitoringActive = false
        val nowElapsedRealtime =
            SystemClock.elapsedRealtime()

        val nowEpochMillis =
            System.currentTimeMillis()

        onMonitoringChanged(
            false,
            nowElapsedRealtime,
            nowEpochMillis,
        )

        onPresenceChanged(
            false,
            nowElapsedRealtime,
            nowEpochMillis,
        )

        mainHandler.removeCallbacks(presenceCheckRunnable)

        val update = presenceTracker.reset()
        emitPresenceUpdate(
            update = update,
            selectedBeacon =
                BeaconPreferences.getSelectedBeacon(
                    applicationContext,
                ),
        )

        stopScannerIfUnused()
        emitScanState()
    }

    // 選択ビーコンの在室判定をリセットし、その結果をFlutterへ通知する(選択ビーコン変更時などに使用)。
    fun resetPresenceForSelectedBeacon() {
        val update = presenceTracker.reset()

        emitPresenceUpdate(
            update = update,
            selectedBeacon =
                BeaconPreferences.getSelectedBeacon(
                    applicationContext,
                ),
        )
    }

    // 現在の在室状態のスナップショットに、監視中フラグと選択ビーコン情報を加えたMapを返す。
    fun getPresenceState(): Map<String, Any?> {
        val selectedBeacon =
            BeaconPreferences.getSelectedBeacon(
                applicationContext,
            )

        return presenceTracker
            .snapshot()
            .toMap()
            .plus(
                mapOf(
                    "isMonitoring" to presenceMonitoringActive,
                    "selectedBeacon" to selectedBeacon?.toMap(),
                ),
            )
    }

    // 保存済みの検出ビーコン一覧を返す。今回のスキャンで検出済みならRSSI等の最新情報を、
    // 未検出なら識別情報のみ(RSSI等はnull)のMapを返す。
    fun getDetectedBeacons(): List<Map<String, Any?>> {
        val persistedIdentities =
            BeaconPreferences.getDetectedBeacons(
                applicationContext,
            )

        return persistedIdentities.map { identity ->
            detectedBeacons[identity.key]?.toMap()
                ?: identity
                    .toMap()
                    .plus(
                        mapOf(
                            "rssi" to null,
                            "txPower" to null,
                            "lastSeenElapsedRealtime" to null,
                            "lastSeenEpochMillis" to null,
                        ),
                    )
        }
    }

    // ディスカバリーと在室監視をすべて停止し、監視中・在室をfalseで通知してトラッカーをリセットする。
    // スキャナー動作中ならハードウェアスキャンも停止してスキャン状態を通知する。
    @SuppressLint("MissingPermission")
    fun stopAll() {
        val nowElapsedRealtime =
            SystemClock.elapsedRealtime()

        val nowEpochMillis =
            System.currentTimeMillis()

        discoveryActive = false
        presenceMonitoringActive = false
        onMonitoringChanged(
            false,
            nowElapsedRealtime,
            nowEpochMillis,
        )

        onPresenceChanged(
            false,
            nowElapsedRealtime,
            nowEpochMillis,
        )
                
        mainHandler.removeCallbacks(presenceCheckRunnable)
        presenceTracker.reset()

        if (!scannerRunning) {
            return
        }

        stopHardwareScan()
        emitScanState()
    }

    // BLEスキャナーが未起動なら起動する。Bluetooth非対応・無効・スキャナー取得不可・権限不足などの場合は
    // 対応するStartResultを返し、起動できればStarted、既に動作中ならAlreadyRunningを返す。
    @SuppressLint("MissingPermission")
    private fun ensureScannerStarted(): StartResult {
        if (scannerRunning) {
            return StartResult.AlreadyRunning
        }

        val bluetoothAdapter =
            bluetoothManager?.adapter
                ?: return StartResult.BluetoothUnsupported

        if (!bluetoothAdapter.isEnabled) {
            return StartResult.BluetoothDisabled
        }

        val scanner =
            bluetoothAdapter.bluetoothLeScanner
                ?: return StartResult.ScannerUnavailable

        return try {
            Log.i(
                TAG,
                "Starting BLE scanner.",
            )

            scanner.startScan(scanCallback)
            scannerRunning = true

            Log.i(
                TAG,
                "BLE scanner started.",
            )

            StartResult.Started
        } catch (securityException: SecurityException) {
            Log.e(
                TAG,
                "BLE scan permission error.",
                securityException,
            )
            StartResult.PermissionDenied
        } catch (exception: Exception) {
            Log.e(
                TAG,
                "BLE scan start error.",
                exception,
            )
            StartResult.Failed(
                exception.message
                    ?: "BLEスキャンを開始できませんでした。",
            )
        }
    }

    // ディスカバリーも在室監視も無効な場合に限り、BLEスキャナーを停止する。
    @SuppressLint("MissingPermission")
    private fun stopScannerIfUnused() {
        if (discoveryActive || presenceMonitoringActive) {
            return
        }

        stopHardwareScan()
    }

    // BLEスキャナーを実際に停止する。例外発生時もログを出してscannerRunningをfalseにする。
    @SuppressLint("MissingPermission")
    private fun stopHardwareScan() {
        if (!scannerRunning) {
            return
        }

        Log.i(
            TAG,
            "Stopping BLE scanner.",
        )

        try {
            bluetoothManager
                ?.adapter
                ?.bluetoothLeScanner
                ?.stopScan(scanCallback)

            Log.i(
                TAG,
                "BLE scanner stopped.",
            )
        } catch (securityException: SecurityException) {
            Log.e(
                TAG,
                "BLE scan stop permission error.",
                securityException,
            )
        } catch (exception: Exception) {
            Log.e(
                TAG,
                "BLE scan stop error.",
                exception,
            )
        } finally {
            scannerRunning = false
        }
    }

    // スキャン結果をiBeaconとして解析し、ディスカバリー中なら候補処理、在室監視中なら在室判定処理に渡す。
    private fun handleScanResult(result: ScanResult) {
        val parsed =
            IBeaconParser.parse(result.scanRecord)
                ?: return

        val nowElapsedRealtime =
            SystemClock.elapsedRealtime()

        val nowEpochMillis =
            System.currentTimeMillis()

        if (discoveryActive) {
            handleDiscoveryResult(
                parsed = parsed,
                rssi = result.rssi,
                nowElapsedRealtime = nowElapsedRealtime,
                nowEpochMillis = nowEpochMillis,
            )
        }

        if (presenceMonitoringActive) {
            handlePresenceResult(
                parsed = parsed,
                rssi = result.rssi,
                nowElapsedRealtime = nowElapsedRealtime,
                nowEpochMillis = nowEpochMillis,
            )
        }
    }

    // ディスカバリー中の検出結果を処理する。検出情報をメモリに保持し、検出済み一覧へ永続化したうえで
    // 新規候補か・選択中かを付けたbeaconDetectedイベントをFlutterへ送信する。
    private fun handleDiscoveryResult(
        parsed: IBeaconParser.ParsedIBeacon,
        rssi: Int,
        nowElapsedRealtime: Long,
        nowEpochMillis: Long,
    ) {
        val detectedBeacon =
            DetectedBeacon(
                identity = parsed.identity,
                rssi = rssi,
                txPower = parsed.txPower,
                lastSeenElapsedRealtime = nowElapsedRealtime,
                lastSeenEpochMillis = nowEpochMillis,
            )

        detectedBeacons[parsed.identity.key] =
            detectedBeacon

        val isNewCandidate =
            BeaconPreferences.addDetectedBeacon(
                context = applicationContext,
                identity = parsed.identity,
            )

        val selectedBeacon =
            BeaconPreferences.getSelectedBeacon(
                applicationContext,
            )

        if (isNewCandidate) {
            Log.i(
                TAG,
                "New iBeacon candidate: " +
                    "uuid=${parsed.identity.uuid}, " +
                    "major=${parsed.identity.major}, " +
                    "minor=${parsed.identity.minor}",
            )
        }

        BeaconEventBridge.emit(
            detectedBeacon
                .toMap()
                .plus(
                    mapOf(
                        "eventType" to "beaconDetected",
                        "isNewCandidate" to isNewCandidate,
                        "isSelected" to
                            (
                                selectedBeacon?.key ==
                                    parsed.identity.key
                            ),
                    ),
                ),
        )
    }

    // 在室監視中の検出結果を処理する。選択ビーコンと一致する場合のみトラッカーに検出を記録し、結果を通知する。
    private fun handlePresenceResult(
        parsed: IBeaconParser.ParsedIBeacon,
        rssi: Int,
        nowElapsedRealtime: Long,
        nowEpochMillis: Long,
    ) {
        val selectedBeacon =
            BeaconPreferences.getSelectedBeacon(
                applicationContext,
            )
                ?: return

        if (parsed.identity.key != selectedBeacon.key) {
            return
        }

        val update =
            presenceTracker.recordDetection(
                elapsedRealtime = nowElapsedRealtime,
                epochMillis = nowEpochMillis,
                rssi = rssi,
                txPower = parsed.txPower,
            )

        emitPresenceUpdate(
            update = update,
            selectedBeacon = selectedBeacon,
        )
    }

    // 現在の在室スナップショットをstateChanged=falseのbeaconPresenceChangedイベントとしてFlutterへ送信する。
    private fun emitPresenceSnapshot(
        selectedBeacon: BeaconIdentity?,
    ) {
        val snapshot = presenceTracker.snapshot()

        BeaconEventBridge.emit(
            snapshot
                .toMap()
                .plus(
                    mapOf(
                        "eventType" to "beaconPresenceChanged",
                        "stateChanged" to false,
                        "isMonitoring" to presenceMonitoringActive,
                        "selectedBeacon" to selectedBeacon?.toMap(),
                    ),
                ),
        )
    }

    // 在室判定の結果を通知する。状態が変化していればonPresenceChangedを呼び、
    // beaconPresenceChangedイベントをFlutterへ送信する。
    private fun emitPresenceUpdate(
        update: BeaconPresenceTracker.PresenceUpdate,
        selectedBeacon: BeaconIdentity?,
    ) {
        if (update.stateChanged) {
            onPresenceChanged(
                update.snapshot.isPresent,
                SystemClock.elapsedRealtime(),
                System.currentTimeMillis(),
            )
        }

        BeaconEventBridge.emit(
            update
                .snapshot
                .toMap()
                .plus(
                    mapOf(
                        "eventType" to "beaconPresenceChanged",
                        "stateChanged" to update.stateChanged,
                        "isMonitoring" to presenceMonitoringActive,
                        "selectedBeacon" to selectedBeacon?.toMap(),
                    ),
                ),
        )
    }

    // スキャナー動作中・ディスカバリー・在室監視の各状態をbeaconScanStateChangedイベントとしてFlutterへ送信する。
    private fun emitScanState() {
        BeaconEventBridge.emit(
            mapOf(
                "eventType" to "beaconScanStateChanged",
                "isScanning" to scannerRunning,
                "isDiscoveryActive" to discoveryActive,
                "isPresenceMonitoringActive" to presenceMonitoringActive,
            ),
        )
    }

    // BLEスキャン失敗のエラーコードを日本語のエラーメッセージに変換して返す。
    private fun scanErrorMessage(errorCode: Int): String {
        return when (errorCode) {
            ScanCallback.SCAN_FAILED_ALREADY_STARTED ->
                "BLEスキャンはすでに開始されています。"

            ScanCallback.SCAN_FAILED_APPLICATION_REGISTRATION_FAILED ->
                "BLEスキャンをAndroidへ登録できませんでした。"

            ScanCallback.SCAN_FAILED_FEATURE_UNSUPPORTED ->
                "この端末は要求されたBLEスキャン機能をサポートしていません。"

            ScanCallback.SCAN_FAILED_INTERNAL_ERROR ->
                "Android内部でBLEスキャンエラーが発生しました。"

            ScanCallback.SCAN_FAILED_OUT_OF_HARDWARE_RESOURCES ->
                "BLEスキャン用のハードウェア資源が不足しています。"

            ScanCallback.SCAN_FAILED_SCANNING_TOO_FREQUENTLY ->
                "BLEスキャンの開始頻度が高すぎます。"

            else ->
                "BLEスキャンに失敗しました。エラーコード: $errorCode"
        }
    }

    // BLEスキャナー起動処理の結果を表すsealedクラス。
    sealed class StartResult {
        // スキャナーを新たに起動できたことを表す。
        data object Started : StartResult()

        // スキャナーが既に動作中であることを表す。
        data object AlreadyRunning : StartResult()

        // 端末がBluetoothに対応していないことを表す。
        data object BluetoothUnsupported : StartResult()

        // Bluetoothが無効になっていることを表す。
        data object BluetoothDisabled : StartResult()

        // BLEスキャナーを取得できなかったことを表す。
        data object ScannerUnavailable : StartResult()

        // BLEスキャンの権限がないことを表す。
        data object PermissionDenied : StartResult()

        // その他の例外でスキャン開始に失敗したことを表す(メッセージ付き)。
        data class Failed(
            val message: String,
        ) : StartResult()
    }

    // 在室監視の開始結果を表すsealedクラス。
    sealed class PresenceMonitoringStartResult {
        // 在室監視を開始できたことを表す。
        data object Started : PresenceMonitoringStartResult()

        // 在室監視が既に動作中であることを表す。
        data object AlreadyRunning : PresenceMonitoringStartResult()

        // 選択ビーコンが未設定のため開始できなかったことを表す。
        data object NoSelectedBeacon : PresenceMonitoringStartResult()

        // BLEスキャナーの起動に失敗したことを表す(起動結果付き)。
        data class ScannerStartFailed(
            val startResult: StartResult,
        ) : PresenceMonitoringStartResult()
    }
}