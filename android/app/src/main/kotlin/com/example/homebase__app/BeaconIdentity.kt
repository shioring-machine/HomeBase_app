package com.example.homebase__app

// iBeaconを一意に識別するUUID・major・minorの組を保持するデータクラス。
data class BeaconIdentity(
    val uuid: String,
    val major: Int,
    val minor: Int,
) {
    // UUID(小文字化)・major・minorを「:」で連結した識別キーを返すゲッター。
    // 保存やMapのキーとして使われる。
    val key: String
        get() = "${uuid.lowercase()}:$major:$minor"

    // 識別情報をFlutterへ渡すためのMap(uuid/major/minor/key)に変換して返す。
    fun toMap(): Map<String, Any> {
        return mapOf(
            "uuid" to uuid,
            "major" to major,
            "minor" to minor,
            "key" to key,
        )
    }

    // BeaconIdentityの生成用ファクトリ関数を持つcompanion object。
    companion object {
        // UUIDをトリム・小文字化し、major/minorが0〜65535の範囲かを検証してBeaconIdentityを生成する。
        // UUIDが空、またはmajor/minorがnull・範囲外の場合はnullを返す。
        fun fromValues(
            uuid: String?,
            major: Int?,
            minor: Int?,
        ): BeaconIdentity? {
            val normalizedUuid = uuid?.trim()?.lowercase().orEmpty()

            if (normalizedUuid.isEmpty()) {
                return null
            }

            if (major == null || major !in 0..65535) {
                return null
            }

            if (minor == null || minor !in 0..65535) {
                return null
            }

            return BeaconIdentity(
                uuid = normalizedUuid,
                major = major,
                minor = minor,
            )
        }
    }
}

// スキャンで検出したビーコンの識別情報・RSSI・TxPower・最終検出時刻を保持するデータクラス。
data class DetectedBeacon(
    val identity: BeaconIdentity,
    val rssi: Int,
    val txPower: Int?,
    val lastSeenElapsedRealtime: Long,
    val lastSeenEpochMillis: Long,
) {
    // 検出ビーコンの情報をFlutterへ送るためのMap(識別情報・RSSI・TxPower・最終検出時刻)に変換して返す。
    fun toMap(): Map<String, Any?> {
        return mapOf(
            "uuid" to identity.uuid,
            "major" to identity.major,
            "minor" to identity.minor,
            "key" to identity.key,
            "rssi" to rssi,
            "txPower" to txPower,
            "lastSeenElapsedRealtime" to lastSeenElapsedRealtime,
            "lastSeenEpochMillis" to lastSeenEpochMillis,
        )
    }
}