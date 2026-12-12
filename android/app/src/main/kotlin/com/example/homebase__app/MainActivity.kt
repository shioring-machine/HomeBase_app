package com.example.homebase__app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// Flutterアプリのホストとなるメインアクティビティ。通知・ビーコン・端末姿勢・フォーカス用の
// MethodChannel/EventChannelを登録し、各ネイティブ機能とFlutterを接続する。
class MainActivity : FlutterActivity() {
    // 各チャネル名とBluetooth権限リクエストコードを定義する。
    companion object {
        private const val NOTIFICATION_METHOD_CHANNEL_NAME =
            "homebase__app/notification"

        private const val NOTIFICATION_EVENT_CHANNEL_NAME =
            "homebase__app/notification_events"

        private const val BEACON_METHOD_CHANNEL_NAME =
            "homebase__app/beacon"

        private const val BEACON_EVENT_CHANNEL_NAME =
            "homebase__app/beacon_events"

        private const val BLUETOOTH_PERMISSION_REQUEST_CODE =
            2001
        private const val ORIENTATION_METHOD_CHANNEL_NAME =
            "homebase__app/device_orientation"
        
        private const val ORIENTATION_EVENT_CHANNEL_NAME =
            "homebase__app/device_orientation_events"

        private const val FOCUS_METHOD_CHANNEL_NAME =
            "homebase__app/focus"

        private const val FOCUS_EVENT_CHANNEL_NAME =
            "homebase__app/focus_events"
    }

    private lateinit var focusSessionTracker:
        FocusSessionTracker

    private lateinit var beaconScanner:
        BeaconScanner

    private lateinit var deviceOrientationMonitor:
        DeviceOrientationMonitor

    private var pendingBluetoothPermissionResult:
        MethodChannel.Result? = null

    // Flutterエンジン構成時に呼ばれる。FocusSessionTracker・BeaconScanner・DeviceOrientationMonitorを生成し、
    // ビーコン在圏/監視状態や伏せ置き/姿勢監視状態の変化をトラッカーへ渡してフォーカスイベントを送るよう接続した後、全チャネルを登録する。
    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine,
    ) {
        super.configureFlutterEngine(flutterEngine)

        focusSessionTracker =
            FocusSessionTracker(
                sessionStore =
                    FocusSessionStore(
                        applicationContext,
                    ),
                coinLedger =
                    FocusCoinLedger(
                        applicationContext,
                    ),
            )

        beaconScanner =
            BeaconScanner(
                context = applicationContext,
                onPresenceChanged =
                    {
                        isPresent,
                        elapsedRealtime,
                        epochMillis,
                    ->
                        emitFocusUpdate(
                            focusSessionTracker
                                .updateBeaconPresence(
                                    isPresent =
                                        isPresent,
                                    nowElapsedRealtime =
                                        elapsedRealtime,
                                    nowEpochMillis =
                                        epochMillis,
                                ),
                        )
                    },
                onMonitoringChanged =
                    {
                        isMonitoring,
                        elapsedRealtime,
                        epochMillis,
                    ->
                        emitFocusUpdate(
                            focusSessionTracker
                                .updateBeaconMonitoring(
                                    isMonitoring =
                                        isMonitoring,
                                    nowElapsedRealtime =
                                        elapsedRealtime,
                                    nowEpochMillis =
                                        epochMillis,
                                ),
                        )
                    },
            )

        deviceOrientationMonitor =
            DeviceOrientationMonitor(
                context = applicationContext,
                onFaceDownConfirmedChanged =
                    {
                        isConfirmed,
                        elapsedRealtime,
                        epochMillis,
                    ->
                        emitFocusUpdate(
                            focusSessionTracker
                                .updateFaceDownConfirmed(
                                    isConfirmed =
                                        isConfirmed,
                                    nowElapsedRealtime =
                                        elapsedRealtime,
                                    nowEpochMillis =
                                        epochMillis,
                                ),
                        )
                    },
                onMonitoringChanged =
                    {
                        isMonitoring,
                        elapsedRealtime,
                        epochMillis,
                    ->
                        emitFocusUpdate(
                            focusSessionTracker
                                .updateOrientationMonitoring(
                                    isMonitoring =
                                        isMonitoring,
                                    nowElapsedRealtime =
                                        elapsedRealtime,
                                    nowEpochMillis =
                                        epochMillis,
                                ),
                        )
                    },
            )

        configureNotificationMethodChannel(flutterEngine)
        configureNotificationEventChannel(flutterEngine)
        configureBeaconMethodChannel(flutterEngine)
        configureBeaconEventChannel(flutterEngine)
        configureOrientationMethodChannel(flutterEngine)
        configureOrientationEventChannel(flutterEngine)
        configureFocusMethodChannel(flutterEngine)
        configureFocusEventChannel(flutterEngine)        
    }

    // "homebase__app/notification" MethodChannelを登録する。Flutterからの openNotificationListenerSettings、
    // isNotificationListenerEnabled、getDetectedLineGroups、getSelectedLineGroup、setSelectedLineGroup（引数groupName）、
    // clearSelectedLineGroup、clearDetectedLineGroups を処理し、それ以外はnotImplementedを返す。
    private fun configureNotificationMethodChannel(
        flutterEngine: FlutterEngine,
    ) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NOTIFICATION_METHOD_CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openNotificationListenerSettings" -> {
                    openNotificationListenerSettings(result)
                }

                "isNotificationListenerEnabled" -> {
                    val enabledPackages =
                        NotificationManagerCompat
                            .getEnabledListenerPackages(this)

                    result.success(
                        enabledPackages.contains(packageName),
                    )
                }

                "getDetectedLineGroups" -> {
                    result.success(
                        LineGroupPreferences.getDetectedGroups(this),
                    )
                }

                "getSelectedLineGroup" -> {
                    result.success(
                        LineGroupPreferences.getSelectedGroup(this),
                    )
                }

                "setSelectedLineGroup" -> {
                    val groupName =
                        call
                            .argument<String>("groupName")
                            ?.trim()
                            .orEmpty()

                    if (groupName.isEmpty()) {
                        result.error(
                            "INVALID_GROUP_NAME",
                            "登録するグループ名が空です。",
                            null,
                        )
                    } else {
                        val saved =
                            LineGroupPreferences.setSelectedGroup(
                                this,
                                groupName,
                            )

                        if (saved) {
                            result.success(true)
                        } else {
                            result.error(
                                "GROUP_SAVE_FAILED",
                                "グループを登録できませんでした。",
                                null,
                            )
                        }
                    }
                }

                "clearSelectedLineGroup" -> {
                    LineGroupPreferences.clearSelectedGroup(this)
                    result.success(null)
                }

                "clearDetectedLineGroups" -> {
                    LineGroupPreferences.clearDetectedGroups(this)
                    result.success(null)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    // "homebase__app/notification_events" EventChannelを登録し、Flutterの購読開始/終了に合わせて
    // NotificationEventBridgeへEventSinkを接続/切断する。
    private fun configureNotificationEventChannel(
        flutterEngine: FlutterEngine,
    ) {
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NOTIFICATION_EVENT_CHANNEL_NAME,
        ).setStreamHandler(
            // Flutter側の購読開始・終了を受け取るStreamHandler。
            object : EventChannel.StreamHandler {
                // Flutter側が購読を開始したときに呼ばれ、EventSinkをNotificationEventBridgeに登録する。
                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?,
                ) {
                    if (events != null) {
                        NotificationEventBridge.attach(events)
                    }
                }

                // Flutter側が購読をキャンセルしたときに呼ばれ、NotificationEventBridgeのEventSinkを解除する。
                override fun onCancel(arguments: Any?) {
                    NotificationEventBridge.detach()
                }
            },
        )
    }

    // "homebase__app/beacon" MethodChannelを登録する。Flutterからの hasBluetoothScanPermission、requestBluetoothScanPermission、
    // start/stopBeaconDiscovery、isBeaconDiscoveryRunning、getDetectedBeacons、clearDetectedBeacons、get/set/clearSelectedBeacon、
    // start/stopBeaconPresenceMonitoring、isBeaconPresenceMonitoring、getBeaconPresenceState を処理する（他はnotImplemented）。
    private fun configureBeaconMethodChannel(
        flutterEngine: FlutterEngine,
    ) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BEACON_METHOD_CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasBluetoothScanPermission" -> {
                    result.success(
                        hasRequiredBluetoothPermissions(),
                    )
                }

                "requestBluetoothScanPermission" -> {
                    requestBluetoothPermissions(result)
                }

                "startBeaconDiscovery" -> {
                    startBeaconDiscovery(result)
                }

                "stopBeaconDiscovery" -> {
                    beaconScanner.stopDiscovery()
                    result.success(null)
                }

                "isBeaconDiscoveryRunning" -> {
                    result.success(
                        beaconScanner.isDiscoveryActive(),
                    )
                }

                "getDetectedBeacons" -> {
                    result.success(
                        beaconScanner.getDetectedBeacons(),
                    )
                }

                "clearDetectedBeacons" -> {
                    BeaconPreferences.clearDetectedBeacons(this)
                    result.success(null)
                }

                "getSelectedBeacon" -> {
                    result.success(
                        BeaconPreferences
                            .getSelectedBeacon(this)
                            ?.toMap(),
                    )
                }

                "setSelectedBeacon" -> {
                    setSelectedBeacon(
                        call = call,
                        result = result,
                    )
                }

                "clearSelectedBeacon" -> {
                    clearSelectedBeacon(result)
                }

                "startBeaconPresenceMonitoring" -> {
                    startBeaconPresenceMonitoring(result)
                }

                "stopBeaconPresenceMonitoring" -> {
                    beaconScanner.stopPresenceMonitoring()
                    result.success(null)
                }

                "isBeaconPresenceMonitoring" -> {
                    result.success(
                        beaconScanner.isPresenceMonitoringActive(),
                    )
                }

                "getBeaconPresenceState" -> {
                    result.success(
                        beaconScanner.getPresenceState(),
                    )
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    // "homebase__app/beacon_events" EventChannelを登録し、購読開始/終了に合わせてBeaconEventBridgeへEventSinkを接続/切断する。
    private fun configureBeaconEventChannel(
        flutterEngine: FlutterEngine,
    ) {
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            BEACON_EVENT_CHANNEL_NAME,
        ).setStreamHandler(
            // Flutter側の購読開始・終了を受け取るStreamHandler。
            object : EventChannel.StreamHandler {
                // Flutter側が購読を開始したときに呼ばれ、EventSinkをBeaconEventBridgeに登録する。
                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?,
                ) {
                    if (events != null) {
                        BeaconEventBridge.attach(events)
                    }
                }

                // Flutter側が購読をキャンセルしたときに呼ばれ、BeaconEventBridgeのEventSinkを解除する。
                override fun onCancel(arguments: Any?) {
                    BeaconEventBridge.detach()
                }
            },
        )
    }

    // 端末の通知アクセス（NotificationListener）設定画面を開く。Flutterの"openNotificationListenerSettings"から呼ばれ、
    // 開けなかった場合はSETTINGS_UNAVAILABLEエラーを返す。
    private fun openNotificationListenerSettings(
        result: MethodChannel.Result,
    ) {
        try {
            startActivity(
                Intent(
                    Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS,
                ),
            )
            result.success(null)
        } catch (exception: Exception) {
            result.error(
                "SETTINGS_UNAVAILABLE",
                "通知アクセス設定画面を開けませんでした。",
                exception.message,
            )
        }
    }

    // ビーコンスキャンに必要な権限がすべて許可済みならtrueを返す。
    private fun hasRequiredBluetoothPermissions(): Boolean {
        val requiredPermissions =
            requiredBluetoothPermissions()

        return requiredPermissions.all { permission: String ->
            ContextCompat.checkSelfPermission(
                this,
                permission,
            ) == PackageManager.PERMISSION_GRANTED
        }
    }

    // OSバージョンに応じた必要権限を返す（Android 12以上はBLUETOOTH_SCAN/BLUETOOTH_CONNECT/精密位置、未満は精密位置のみ）。
    private fun requiredBluetoothPermissions(): Array<String> {
        return if (
            Build.VERSION.SDK_INT >=
            Build.VERSION_CODES.S
        ) {
            arrayOf(
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.ACCESS_FINE_LOCATION,
            )
        } else {
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
            )
        }
    }

    // Flutterの"requestBluetoothScanPermission"から呼ばれる。許可済みなら即trueを返し、要求中ならエラーを返す。
    // それ以外は権限ダイアログを表示し、結果はonRequestPermissionsResultで返す。
    private fun requestBluetoothPermissions(
        result: MethodChannel.Result,
    ) {
        if (hasRequiredBluetoothPermissions()) {
            result.success(true)
            return
        }

        if (pendingBluetoothPermissionResult != null) {
            result.error(
                "PERMISSION_REQUEST_IN_PROGRESS",
                "Bluetooth権限の確認処理がすでに進行中です。",
                null,
            )
            return
        }

        pendingBluetoothPermissionResult = result

        ActivityCompat.requestPermissions(
            this,
            requiredBluetoothPermissions(),
            BLUETOOTH_PERMISSION_REQUEST_CODE,
        )
    }

    // Flutterの"startBeaconDiscovery"から呼ばれ、権限を確認してiBeaconの検出スキャンを開始する。
    // 開始済みを含め成功ならtrue、失敗時は原因に応じたエラーコードを返す。
    private fun startBeaconDiscovery(
        result: MethodChannel.Result,
    ) {
        if (!hasRequiredBluetoothPermissions()) {
            result.error(
                "BLUETOOTH_PERMISSION_REQUIRED",
                "iBeaconを検出するにはBluetooth権限が必要です。",
                null,
            )
            return
        }

        when (
            val startResult =
                beaconScanner.startDiscovery()
        ) {
            BeaconScanner.StartResult.Started -> {
                result.success(true)
            }

            BeaconScanner.StartResult.AlreadyRunning -> {
                result.success(true)
            }

            BeaconScanner.StartResult.BluetoothUnsupported -> {
                result.error(
                    "BLUETOOTH_UNSUPPORTED",
                    "この端末はBluetoothをサポートしていません。",
                    null,
                )
            }

            BeaconScanner.StartResult.BluetoothDisabled -> {
                result.error(
                    "BLUETOOTH_DISABLED",
                    "端末のBluetoothをオンにしてください。",
                    null,
                )
            }

            BeaconScanner.StartResult.ScannerUnavailable -> {
                result.error(
                    "BLE_SCANNER_UNAVAILABLE",
                    "この端末ではBLEスキャナーを利用できません。",
                    null,
                )
            }

            BeaconScanner.StartResult.PermissionDenied -> {
                result.error(
                    "BLUETOOTH_PERMISSION_REQUIRED",
                    "Bluetoothスキャン権限が許可されていません。",
                    null,
                )
            }

            is BeaconScanner.StartResult.Failed -> {
                result.error(
                    "BEACON_SCAN_START_FAILED",
                    startResult.message,
                    null,
                )
            }
        }
    }

    // Flutterの"startBeaconPresenceMonitoring"から呼ばれ、権限を確認して登録済みビーコンの在圏監視を開始する。
    // 未登録ならNO_SELECTED_BEACON、スキャナー起動失敗時はsendScannerStartErrorでエラーを返す。
    private fun startBeaconPresenceMonitoring(
        result: MethodChannel.Result,
    ) {
        if (!hasRequiredBluetoothPermissions()) {
            result.error(
                "BLUETOOTH_PERMISSION_REQUIRED",
                "在圏監視を開始するにはBluetooth権限が必要です。",
                null,
            )
            return
        }

        when (
            val monitoringResult =
                beaconScanner.startPresenceMonitoring()
        ) {
            BeaconScanner.PresenceMonitoringStartResult.Started -> {
                result.success(true)
            }

            BeaconScanner.PresenceMonitoringStartResult.AlreadyRunning -> {
                result.success(true)
            }

            BeaconScanner.PresenceMonitoringStartResult.NoSelectedBeacon -> {
                result.error(
                    "NO_SELECTED_BEACON",
                    "在圏監視を開始する前にiBeaconを1件登録してください。",
                    null,
                )
            }

            is BeaconScanner.PresenceMonitoringStartResult.ScannerStartFailed -> {
                sendScannerStartError(
                    startResult = monitoringResult.startResult,
                    defaultErrorCode =
                        "BEACON_PRESENCE_MONITORING_START_FAILED",
                    result = result,
                )
            }
        }
    }

    // スキャナー起動結果をMethodChannelの応答に変換する。成功系はtrue、失敗系は原因別のエラーを返し、
    // 汎用的な失敗（Failed）にはdefaultErrorCodeを使う。
    private fun sendScannerStartError(
        startResult: BeaconScanner.StartResult,
        defaultErrorCode: String,
        result: MethodChannel.Result,
    ) {
        when (startResult) {
            BeaconScanner.StartResult.Started,
            BeaconScanner.StartResult.AlreadyRunning,
            -> {
                result.success(true)
            }

            BeaconScanner.StartResult.BluetoothUnsupported -> {
                result.error(
                    "BLUETOOTH_UNSUPPORTED",
                    "この端末はBluetoothをサポートしていません。",
                    null,
                )
            }

            BeaconScanner.StartResult.BluetoothDisabled -> {
                result.error(
                    "BLUETOOTH_DISABLED",
                    "端末のBluetoothをオンにしてください。",
                    null,
                )
            }

            BeaconScanner.StartResult.ScannerUnavailable -> {
                result.error(
                    "BLE_SCANNER_UNAVAILABLE",
                    "この端末ではBLEスキャナーを利用できません。",
                    null,
                )
            }

            BeaconScanner.StartResult.PermissionDenied -> {
                result.error(
                    "BLUETOOTH_PERMISSION_REQUIRED",
                    "Bluetoothスキャン権限が許可されていません。",
                    null,
                )
            }

            is BeaconScanner.StartResult.Failed -> {
                result.error(
                    defaultErrorCode,
                    startResult.message,
                    null,
                )
            }
        }
    }

    // Flutterの"setSelectedBeacon"から呼ばれ、引数uuid/major/minorから監視対象ビーコンを登録して在圏状態をリセットする。
    // 値が不正ならINVALID_BEACON、保存失敗ならBEACON_SAVE_FAILEDエラーを返す。
    private fun setSelectedBeacon(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val uuid =
            call
                .argument<String>("uuid")
                ?.trim()

        val major =
            numberArgumentToInt(
                call.argument<Any>("major"),
            )

        val minor =
            numberArgumentToInt(
                call.argument<Any>("minor"),
            )

        val identity =
            BeaconIdentity.fromValues(
                uuid = uuid,
                major = major,
                minor = minor,
            )

        if (identity == null) {
            result.error(
                "INVALID_BEACON",
                "UUID、major、minorの値が正しくありません。",
                null,
            )
            return
        }

        val saved =
            BeaconPreferences.setSelectedBeacon(
                context = this,
                identity = identity,
            )

        if (saved) {
            beaconScanner.resetPresenceForSelectedBeacon()
            result.success(true)
        } else {
            result.error(
                "BEACON_SAVE_FAILED",
                "iBeaconを登録できませんでした。",
                null,
            )
        }
    }

    // Flutterの"clearSelectedBeacon"から呼ばれ、在圏監視中なら停止した上で登録ビーコンを削除し在圏状態をリセットする。
    private fun clearSelectedBeacon(
        result: MethodChannel.Result,
    ) {
        if (beaconScanner.isPresenceMonitoringActive()) {
            beaconScanner.stopPresenceMonitoring()
        }

        BeaconPreferences.clearSelectedBeacon(this)
        beaconScanner.resetPresenceForSelectedBeacon()

        result.success(null)
    }

    // Flutterから渡された数値引数（Int/Long/その他Number）をIntに変換する。Intの範囲外や数値以外はnullを返す。
    private fun numberArgumentToInt(
        value: Any?,
    ): Int? {
        return when (value) {
            is Int -> value

            is Long -> {
                if (value in Int.MIN_VALUE.toLong()..Int.MAX_VALUE.toLong()) {
                    value.toInt()
                } else {
                    null
                }
            }

            is Number -> {
                val longValue = value.toLong()
                if (longValue in Int.MIN_VALUE.toLong()..Int.MAX_VALUE.toLong()) {
                    longValue.toInt()
                } else {
                    null
                }
            }

            else -> null
        }
    }

    // 権限ダイアログの結果を受け取るコールバック。Bluetooth権限のリクエストであれば、
    // 保留中のFlutter呼び出しへ必要権限がすべて許可されたかどうかを返す。
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(
            requestCode,
            permissions,
            grantResults,
        )

        if (
            requestCode !=
            BLUETOOTH_PERMISSION_REQUEST_CODE
        ) {
            return
        }

        val result =
            pendingBluetoothPermissionResult
                ?: return

        pendingBluetoothPermissionResult = null

        result.success(
            hasRequiredBluetoothPermissions(),
        )
    }

    // アクティビティ破棄時に呼ばれる。ビーコンスキャン・姿勢監視を停止し、保留中の権限要求にエラーを返し、
    // フォーカス状態をリセットして結果を送信した上で、各EventBridgeを切断する。
    override fun onDestroy() {
        if (::beaconScanner.isInitialized) {
            beaconScanner.stopAll()
        }

        pendingBluetoothPermissionResult?.error(
            "ACTIVITY_DESTROYED",
            "権限確認中に画面が終了しました。",
            null,
        )

        pendingBluetoothPermissionResult = null

        NotificationEventBridge.detach()
        BeaconEventBridge.detach()
        if (::deviceOrientationMonitor.isInitialized) {
            deviceOrientationMonitor.stop()
        }

        DeviceOrientationEventBridge.detach()

        if (::focusSessionTracker.isInitialized) {
            emitFocusUpdate(
                focusSessionTracker.reset(),
            )
        }

        FocusEventBridge.detach()

        super.onDestroy()     
    }


    // "homebase__app/device_orientation" MethodChannelを登録する。Flutterからの isGravitySensorAvailable、
    // start/stopDeviceOrientationMonitoring、isDeviceOrientationMonitoring、getDeviceOrientationState を処理する（他はnotImplemented）。
    private fun configureOrientationMethodChannel(
        flutterEngine: FlutterEngine,
    ) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ORIENTATION_METHOD_CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isGravitySensorAvailable" -> {
                    result.success(
                        deviceOrientationMonitor
                            .isSensorAvailable(),
                    )
                }

                "startDeviceOrientationMonitoring" -> {
                    startDeviceOrientationMonitoring(
                        result,
                    )
                }

                "stopDeviceOrientationMonitoring" -> {
                    deviceOrientationMonitor.stop()
                    result.success(null)
                }

                "isDeviceOrientationMonitoring" -> {
                    result.success(
                        deviceOrientationMonitor
                            .isMonitoring(),
                    )
                }

                "getDeviceOrientationState" -> {
                    result.success(
                        deviceOrientationMonitor.getState(),
                    )
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    // "homebase__app/device_orientation_events" EventChannelを登録し、購読開始/終了に合わせて
    // DeviceOrientationEventBridgeへEventSinkを接続/切断する。
    private fun configureOrientationEventChannel(
        flutterEngine: FlutterEngine,
    ) {
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ORIENTATION_EVENT_CHANNEL_NAME,
        ).setStreamHandler(
            // Flutter側の購読開始・終了を受け取るStreamHandler。
            object : EventChannel.StreamHandler {
                // Flutter側が購読を開始したときに呼ばれ、EventSinkをDeviceOrientationEventBridgeに登録する。
                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?,
                ) {
                    if (events != null) {
                        DeviceOrientationEventBridge
                            .attach(events)
                    }
                }

                // Flutter側が購読をキャンセルしたときに呼ばれ、DeviceOrientationEventBridgeのEventSinkを解除する。
                override fun onCancel(
                    arguments: Any?,
                ) {
                    DeviceOrientationEventBridge.detach()
                }
            },
        )
    }

    // Flutterの"startDeviceOrientationMonitoring"から呼ばれ、重力センサーによる端末姿勢の監視を開始する。
    // 開始済みを含め成功ならtrue、センサー利用不可や登録失敗時はエラーを返す。
    private fun startDeviceOrientationMonitoring(
        result: MethodChannel.Result,
    ) {
        when (
            deviceOrientationMonitor.start()
        ) {
            DeviceOrientationMonitor
                .StartResult
                .Started,
            DeviceOrientationMonitor
                .StartResult
                .AlreadyRunning,
            -> {
                result.success(true)
            }

            DeviceOrientationMonitor
                .StartResult
                .SensorManagerUnavailable,
            -> {
                result.error(
                    "SENSOR_MANAGER_UNAVAILABLE",
                    "Androidのセンサーサービスを利用できません。",
                    null,
                )
            }

            DeviceOrientationMonitor
                .StartResult
                .GravitySensorUnavailable,
            -> {
                result.error(
                    "GRAVITY_SENSOR_UNAVAILABLE",
                    "この端末では重力センサーを利用できません。",
                    null,
                )
            }

            DeviceOrientationMonitor
                .StartResult
                .RegistrationFailed,
            -> {
                result.error(
                    "GRAVITY_SENSOR_REGISTRATION_FAILED",
                    "重力センサーの監視を開始できませんでした。",
                    null,
                )
            }
        }
    }
    // "homebase__app/focus" MethodChannelを登録する。Flutterからの getFocusState、getFocusSessionHistory、
    // clearFocusSessionHistory、getFocusCoinBalance、getFocusCoinTransactions を処理する（他はnotImplemented）。
    private fun configureFocusMethodChannel(
        flutterEngine: FlutterEngine,
    ) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FOCUS_METHOD_CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getFocusState" -> {
                    result.success(
                        focusSessionTracker.getState(),
                    )
                }

                "getFocusSessionHistory" -> {
                    result.success(
                        focusSessionTracker.getHistory(),
                    )
                }

                "clearFocusSessionHistory" -> {
                    focusSessionTracker.clearHistory()
                    result.success(null)
                }
                "getFocusCoinBalance" -> {
                    result.success(
                        focusSessionTracker.getCoinBalance(),
                    )
                }

                "getFocusCoinTransactions" -> {
                    result.success(
                        focusSessionTracker.getCoinTransactions(),
                    )
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    // "homebase__app/focus_events" EventChannelを登録する。購読開始時はFocusEventBridgeへ接続して
    // 現在のフォーカス状態を1件送信し、購読終了時は切断する。
    private fun configureFocusEventChannel(
        flutterEngine: FlutterEngine,
    ) {
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FOCUS_EVENT_CHANNEL_NAME,
        ).setStreamHandler(
            // Flutter側の購読開始・終了を受け取るStreamHandler。
            object : EventChannel.StreamHandler {
                // Flutter側が購読を開始したときに呼ばれ、EventSinkをFocusEventBridgeに登録し、
                // 現在状態をfocusStateChanged（stateChanged=false, transition=NONE）として即時送信する。
                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?,
                ) {
                    if (events != null) {
                        FocusEventBridge.attach(events)

                        FocusEventBridge.emit(
                            focusSessionTracker
                                .getState()
                                .plus(
                                    mapOf(
                                        "eventType" to
                                            "focusStateChanged",
                                        "stateChanged" to
                                            false,
                                        "transition" to
                                            "NONE",
                                    ),
                                ),
                        )
                    }
                }

                // Flutter側が購読をキャンセルしたときに呼ばれ、FocusEventBridgeのEventSinkを解除する。
                override fun onCancel(
                    arguments: Any?,
                ) {
                    FocusEventBridge.detach()
                }
            },
        )
    }

    // FocusUpdateのスナップショットにeventType=focusStateChanged・stateChanged・transitionを加えたイベントを
    // FocusEventBridge経由でFlutterへ送信する。
    private fun emitFocusUpdate(
        update:
            FocusSessionTracker.FocusUpdate,
    ) {
        val snapshotMap:
            Map<String, Any?> =
            update.snapshot.toMap()

        val event:
            Map<String, Any?> =
            snapshotMap + mapOf(
                "eventType" to
                    "focusStateChanged",
                "stateChanged" to
                    update.stateChanged,
                "transition" to
                    update.transition.name,
            )

        FocusEventBridge.emit(
            event,
        )
    }
}