package com.example.homebase__app

import android.bluetooth.le.ScanRecord
import java.nio.ByteBuffer
import java.util.UUID

// BLEスキャン結果のメーカー固有データからiBeacon情報を解析するobject。
object IBeaconParser {
    private const val APPLE_MANUFACTURER_ID = 0x004C
    private const val IBEACON_TYPE = 0x02
    private const val IBEACON_LENGTH = 0x15
    private const val MINIMUM_DATA_LENGTH = 23

    // 解析したiBeaconの識別情報とTxPowerを保持するデータクラス。
    data class ParsedIBeacon(
        val identity: BeaconIdentity,
        val txPower: Int,
    )

    // ScanRecordからApple(0x004C)のメーカー固有データを取り出し、iBeacon形式(type=0x02, length=0x15)なら
    // UUID・major・minor・TxPowerを解析してParsedIBeaconを返す。iBeaconでない・不正な場合はnullを返す。
    fun parse(scanRecord: ScanRecord?): ParsedIBeacon? {
        val manufacturerData =
            scanRecord
                ?.getManufacturerSpecificData(APPLE_MANUFACTURER_ID)
                ?: return null

        if (manufacturerData.size < MINIMUM_DATA_LENGTH) {
            return null
        }

        val type = manufacturerData[0].toInt() and 0xFF
        val length = manufacturerData[1].toInt() and 0xFF

        if (type != IBEACON_TYPE || length != IBEACON_LENGTH) {
            return null
        }

        val uuidBytes = manufacturerData.copyOfRange(2, 18)
        val uuid = bytesToUuid(uuidBytes).toString().lowercase()

        val major =
            ((manufacturerData[18].toInt() and 0xFF) shl 8) or
                (manufacturerData[19].toInt() and 0xFF)

        val minor =
            ((manufacturerData[20].toInt() and 0xFF) shl 8) or
                (manufacturerData[21].toInt() and 0xFF)

        val txPower = manufacturerData[22].toInt()

        val identity =
            BeaconIdentity.fromValues(
                uuid = uuid,
                major = major,
                minor = minor,
            ) ?: return null

        return ParsedIBeacon(
            identity = identity,
            txPower = txPower,
        )
    }

    // 16バイトの配列を上位8バイト・下位8バイトのlongとして読み取り、UUIDに変換して返す。
    private fun bytesToUuid(bytes: ByteArray): UUID {
        require(bytes.size == 16)

        val byteBuffer = ByteBuffer.wrap(bytes)
        val mostSignificantBits = byteBuffer.long
        val leastSignificantBits = byteBuffer.long

        return UUID(
            mostSignificantBits,
            leastSignificantBits,
        )
    }
}