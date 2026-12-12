package com.example.homebase__app

import android.content.Context

// 検出済みビーコン一覧と選択中ビーコンをSharedPreferencesに永続化するobject。
object BeaconPreferences {
    private const val PREFERENCES_NAME = "beacon_preferences"
    private const val KEY_DETECTED_BEACONS = "detected_beacons"
    private const val KEY_SELECTED_BEACON = "selected_beacon"

    // 検出済みビーコンのキーをSharedPreferencesの集合に追加する。
    // 新規に追加された場合はtrue、既に登録済みの場合はfalseを返す。
    fun addDetectedBeacon(
        context: Context,
        identity: BeaconIdentity,
    ): Boolean {
        val preferences =
            context.getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )

        val currentValues =
            preferences
                .getStringSet(
                    KEY_DETECTED_BEACONS,
                    emptySet(),
                )
                ?.toMutableSet()
                ?: mutableSetOf()

        val added = currentValues.add(identity.key)

        if (!added) {
            return false
        }

        preferences
            .edit()
            .putStringSet(
                KEY_DETECTED_BEACONS,
                currentValues.toSet(),
            )
            .apply()

        return true
    }

    // 保存済みの検出ビーコン一覧を読み出し、BeaconIdentityに変換して
    // UUID・major・minorの順でソートしたリストを返す。
    fun getDetectedBeacons(
        context: Context,
    ): List<BeaconIdentity> {
        val preferences =
            context.getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )

        return preferences
            .getStringSet(
                KEY_DETECTED_BEACONS,
                emptySet(),
            )
            .orEmpty()
            .mapNotNull(::parseKey)
            .sortedWith(
                compareBy<BeaconIdentity>(
                    { it.uuid },
                    { it.major },
                    { it.minor },
                ),
            )
    }

    // 保存済みの検出ビーコン一覧をSharedPreferencesから削除する。
    fun clearDetectedBeacons(context: Context) {
        context
            .getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )
            .edit()
            .remove(KEY_DETECTED_BEACONS)
            .apply()
    }

    // 指定ビーコンを検出済み一覧にも追加したうえで、選択中ビーコンとして保存する。
    // commit()で同期保存し、保存に成功したかどうかを返す。
    fun setSelectedBeacon(
        context: Context,
        identity: BeaconIdentity,
    ): Boolean {
        addDetectedBeacon(
            context = context,
            identity = identity,
        )

        return context
            .getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )
            .edit()
            .putString(
                KEY_SELECTED_BEACON,
                identity.key,
            )
            .commit()
    }

    // 保存されている選択中ビーコンのキーを読み出し、BeaconIdentityに変換して返す(未設定・不正ならnull)。
    fun getSelectedBeacon(
        context: Context,
    ): BeaconIdentity? {
        val preferences =
            context.getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )

        return parseKey(
            preferences.getString(
                KEY_SELECTED_BEACON,
                null,
            ),
        )
    }

    // 選択中ビーコンの設定をSharedPreferencesから削除する。
    fun clearSelectedBeacon(context: Context) {
        context
            .getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )
            .edit()
            .remove(KEY_SELECTED_BEACON)
            .apply()
    }

    // 「uuid:major:minor」形式のキー文字列を分解してBeaconIdentityに変換する。
    // 形式不正や値が無効な場合はnullを返す。
    private fun parseKey(value: String?): BeaconIdentity? {
        val parts = value?.split(':') ?: return null

        if (parts.size != 3) {
            return null
        }

        return BeaconIdentity.fromValues(
            uuid = parts[0],
            major = parts[1].toIntOrNull(),
            minor = parts[2].toIntOrNull(),
        )
    }
}