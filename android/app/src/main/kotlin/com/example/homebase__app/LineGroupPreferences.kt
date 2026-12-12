package com.example.homebase__app

import android.content.Context

// LINEの検出済みグループ名一覧と、監視対象として選択されたグループ名をSharedPreferencesで保存・取得するシングルトン。
object LineGroupPreferences {
    private const val PREFERENCES_NAME = "line_group_preferences"
    private const val KEY_DETECTED_GROUPS = "detected_groups"
    private const val KEY_SELECTED_GROUP = "selected_group"

    // グループ名を正規化して検出済みグループ集合に追加・保存する。
    // 正規化後に空ならfalse、新規追加ならtrue、既に存在すればfalseを返す。
    fun addDetectedGroup(
        context: Context,
        groupName: String,
    ): Boolean {
        val normalizedName = normalizeGroupName(groupName)

        if (normalizedName.isEmpty()) {
            return false
        }

        val preferences =
            context.getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )

        val currentGroups =
            preferences
                .getStringSet(KEY_DETECTED_GROUPS, emptySet())
                .orEmpty()
                .toMutableSet()

        val wasAdded = currentGroups.add(normalizedName)

        if (wasAdded) {
            preferences
                .edit()
                .putStringSet(
                    KEY_DETECTED_GROUPS,
                    currentGroups.toSet(),
                )
                .apply()
        }

        return wasAdded
    }

    // 保存済みの検出グループ名を正規化・空除外・重複除去し、大文字小文字を区別しない順にソートして返す。
    fun getDetectedGroups(context: Context): List<String> {
        val preferences =
            context.getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )

        return preferences
            .getStringSet(KEY_DETECTED_GROUPS, emptySet())
            .orEmpty()
            .map(::normalizeGroupName)
            .filter(String::isNotEmpty)
            .distinct()
            .sortedWith(String.CASE_INSENSITIVE_ORDER)
    }

    // 検出済みグループ名の一覧をSharedPreferencesから削除する。
    fun clearDetectedGroups(context: Context) {
        context
            .getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )
            .edit()
            .remove(KEY_DETECTED_GROUPS)
            .apply()
    }

    // 監視対象グループ名を正規化して保存する（検出済み一覧にも追加する）。
    // 正規化後に空ならfalse、保存した場合はtrueを返す。
    fun setSelectedGroup(
        context: Context,
        groupName: String,
    ): Boolean {
        val normalizedName = normalizeGroupName(groupName)

        if (normalizedName.isEmpty()) {
            return false
        }

        addDetectedGroup(context, normalizedName)

        context
            .getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )
            .edit()
            .putString(KEY_SELECTED_GROUP, normalizedName)
            .apply()

        return true
    }

    // 保存されている選択中グループ名を正規化して返す。未設定または空の場合はnullを返す。
    fun getSelectedGroup(context: Context): String? {
        val preferences =
            context.getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )

        return preferences
            .getString(KEY_SELECTED_GROUP, null)
            ?.let(::normalizeGroupName)
            ?.takeIf(String::isNotEmpty)
    }

    // 選択中グループ名の設定をSharedPreferencesから削除する。
    fun clearSelectedGroup(context: Context) {
        context
            .getSharedPreferences(
                PREFERENCES_NAME,
                Context.MODE_PRIVATE,
            )
            .edit()
            .remove(KEY_SELECTED_GROUP)
            .apply()
    }

    // 前後の空白を除去し、連続する空白文字を半角スペース1つにまとめたグループ名を返す。
    private fun normalizeGroupName(value: String): String {
        return value
            .trim()
            .replace(Regex("\\s+"), " ")
    }
}
