package com.example.homebase__app

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

// 完了したフォーカスセッションに対するコイン付与の取引履歴（台帳）をSharedPreferencesにJSONで永続化するクラス。
class FocusCoinLedger(context: Context) {
    // 保存先名・キー名と、1コインあたりの集中時間（60,000ミリ秒）を定義する。
    companion object {
        private const val PREFERENCES_NAME = "homebase_focus_coin_ledger"
        private const val KEY_TRANSACTIONS = "transactions"
        private const val COIN_UNIT_MILLIS = 60_000L
    }

    private val preferences = context.applicationContext.getSharedPreferences(
        PREFERENCES_NAME,
        Context.MODE_PRIVATE,
    )

    // 完了セッションに対し、集中時間1分ごとに1コインを付与して台帳に記録し、結果をCoinAwardResultで返す。
    // 同じセッションIDに付与済みなら再付与せず既存取引を返し、1分未満（負値含む）なら付与しない。
    // sessionIdが空白の場合はIllegalArgumentExceptionを投げる。
    @Synchronized
    fun awardCompletedSession(
        sessionId: String,
        durationMillis: Long,
        createdEpochMillis: Long,
    ): CoinAwardResult {
        val normalizedSessionId = sessionId.trim()
        require(normalizedSessionId.isNotEmpty()) {
            "sessionId must not be blank."
        }

        val transactionId = rewardTransactionId(normalizedSessionId)
        val transactions = readTransactions()
        val existing = transactions.firstOrNull {
            it.transactionId == transactionId
        }

        if (existing != null) {
            return CoinAwardResult(
                awarded = false,
                awardedCoins = existing.amount,
                balance = calculateBalance(transactions),
                transaction = existing,
            )
        }

        val awardedCoins = durationMillis.coerceAtLeast(0L) / COIN_UNIT_MILLIS

        if (awardedCoins <= 0L) {
            return CoinAwardResult(
                awarded = false,
                awardedCoins = 0L,
                balance = calculateBalance(transactions),
                transaction = null,
            )
        }

        val transaction = CoinTransaction(
            transactionId = transactionId,
            type = CoinTransactionType.FOCUS_REWARD.name,
            amount = awardedCoins,
            sessionId = normalizedSessionId,
            createdEpochMillis = createdEpochMillis,
        )
        val updatedTransactions = listOf(transaction) + transactions

        writeTransactions(updatedTransactions)

        return CoinAwardResult(
            awarded = true,
            awardedCoins = awardedCoins,
            balance = calculateBalance(updatedTransactions),
            transaction = transaction,
        )
    }

    // 渡されたセッションのうちステータスがCOMPLETEDのものに未付与分のコインを付与し、
    // 新規付与したセッション数・コイン数と最新残高をCoinReconciliationResultで返す。
    @Synchronized
    fun reconcileCompletedSessions(
        sessions: List<FocusSessionStore.StoredSession>,
    ): CoinReconciliationResult {
        var awardedSessionCount = 0
        var awardedCoins = 0L

        sessions.forEach { session ->
            if (session.status != "COMPLETED") {
                return@forEach
            }

            val result = awardCompletedSession(
                sessionId = session.sessionId,
                durationMillis = session.durationMillis,
                createdEpochMillis = session.endedEpochMillis,
            )

            if (result.awarded) {
                awardedSessionCount += 1
                awardedCoins += result.awardedCoins
            }
        }

        return CoinReconciliationResult(
            awardedSessionCount = awardedSessionCount,
            awardedCoins = awardedCoins,
            balance = getBalance(),
        )
    }

    // 台帳の全取引額を合計した現在のコイン残高を返す。
    @Synchronized
    fun getBalance(): Long {
        return calculateBalance(readTransactions())
    }

    // 保存されている全取引をMap形式のリスト（新しい順）で返す。
    @Synchronized
    fun getTransactions(): List<Map<String, Any?>> {
        return readTransactions().map(CoinTransaction::toMap)
    }

    // セッションIDから集中報酬用の取引ID（"FOCUS_REWARD:<sessionId>"）を生成する。
    private fun rewardTransactionId(sessionId: String): String {
        return "${CoinTransactionType.FOCUS_REWARD.name}:$sessionId"
    }

    // 取引リストの金額を合計して残高を返す。
    private fun calculateBalance(
        transactions: List<CoinTransaction>,
    ): Long {
        return transactions.sumOf(CoinTransaction::amount)
    }

    // 取引リストをJSON配列文字列にしてSharedPreferencesへ同期保存（commit）する。保存に失敗したら例外を投げる。
    private fun writeTransactions(
        transactions: List<CoinTransaction>,
    ) {
        val array = JSONArray()
        transactions.forEach { transaction ->
            array.put(transaction.toJson())
        }

        val saved = preferences
            .edit()
            .putString(KEY_TRANSACTIONS, array.toString())
            .commit()

        check(saved) {
            "Failed to persist the focus coin ledger."
        }
    }

    // SharedPreferencesからJSON配列を読み込み取引リストに復元する。未保存または解析失敗時は空リストを返す。
    private fun readTransactions(): List<CoinTransaction> {
        val raw = preferences.getString(KEY_TRANSACTIONS, null)
            ?: return emptyList()

        return try {
            val array = JSONArray(raw)
            buildList {
                for (index in 0 until array.length()) {
                    add(
                        CoinTransaction.fromJson(
                            array.getJSONObject(index),
                        ),
                    )
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    // コイン取引の種別（現在は集中報酬FOCUS_REWARDのみ）。
    enum class CoinTransactionType {
        FOCUS_REWARD,
    }

    // コイン付与処理の結果（新規付与したか・付与/既存コイン数・残高・対象取引）を表す。
    data class CoinAwardResult(
        val awarded: Boolean,
        val awardedCoins: Long,
        val balance: Long,
        val transaction: CoinTransaction?,
    )

    // 一括照合処理の結果（新規付与セッション数・付与コイン数・残高）を表す。
    data class CoinReconciliationResult(
        val awardedSessionCount: Int,
        val awardedCoins: Long,
        val balance: Long,
    )

    // 台帳に記録される1件のコイン取引を表すデータクラス。
    data class CoinTransaction(
        val transactionId: String,
        val type: String,
        val amount: Long,
        val sessionId: String,
        val createdEpochMillis: Long,
    ) {
        // 取引をSharedPreferences保存用のJSONObjectに変換する。
        fun toJson(): JSONObject = JSONObject().apply {
            put("transactionId", transactionId)
            put("type", type)
            put("amount", amount)
            put("sessionId", sessionId)
            put("createdEpochMillis", createdEpochMillis)
        }

        // 取引をFlutterへ返すためのMapに変換する。
        fun toMap(): Map<String, Any?> = mapOf(
            "transactionId" to transactionId,
            "type" to type,
            "amount" to amount,
            "sessionId" to sessionId,
            "createdEpochMillis" to createdEpochMillis,
        )

        // JSONから取引を復元するファクトリを持つcompanion object。
        companion object {
            // JSONObjectからCoinTransactionを復元する。
            fun fromJson(json: JSONObject): CoinTransaction {
                return CoinTransaction(
                    transactionId = json.getString("transactionId"),
                    type = json.getString("type"),
                    amount = json.getLong("amount"),
                    sessionId = json.getString("sessionId"),
                    createdEpochMillis = json.getLong(
                        "createdEpochMillis",
                    ),
                )
            }
        }
    }
}