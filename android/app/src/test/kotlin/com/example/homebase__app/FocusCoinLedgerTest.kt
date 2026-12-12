package com.example.homebase__app

import android.content.Context
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

// FocusCoinLedgerの付与・重複防止・永続化・照合の挙動を検証するRobolectricテスト。
@RunWith(RobolectricTestRunner::class)
class FocusCoinLedgerTest {
    private lateinit var context: Context

    // 各テスト前にコイン台帳とフォーカスセッションのSharedPreferencesを空にする。
    @Before
    fun setUp() {
        context = RuntimeEnvironment.getApplication()

        context
            .getSharedPreferences(
                "homebase_focus_coin_ledger",
                Context.MODE_PRIVATE,
            )
            .edit()
            .clear()
            .commit()

        context
            .getSharedPreferences(
                "homebase_focus_sessions",
                Context.MODE_PRIVATE,
            )
            .edit()
            .clear()
            .commit()
    }

    // 集中時間が1分単位で切り捨て換算され（1分未満は付与なし）、残高と取引件数が正しいことを検証する。
    @Test
    fun awardCompletedSessionUsesWholeMinutes() {
        val ledger = FocusCoinLedger(context)

        val belowOneMinute = ledger.awardCompletedSession(
            sessionId = "below-one-minute",
            durationMillis = 59_999L,
            createdEpochMillis = 1_000L,
        )
        val exactlyOneMinute = ledger.awardCompletedSession(
            sessionId = "exactly-one-minute",
            durationMillis = 60_000L,
            createdEpochMillis = 2_000L,
        )
        val belowTwoMinutes = ledger.awardCompletedSession(
            sessionId = "below-two-minutes",
            durationMillis = 119_999L,
            createdEpochMillis = 3_000L,
        )
        val exactlyTwoMinutes = ledger.awardCompletedSession(
            sessionId = "exactly-two-minutes",
            durationMillis = 120_000L,
            createdEpochMillis = 4_000L,
        )

        assertFalse(belowOneMinute.awarded)
        assertEquals(0L, belowOneMinute.awardedCoins)
        assertNull(belowOneMinute.transaction)

        assertTrue(exactlyOneMinute.awarded)
        assertEquals(1L, exactlyOneMinute.awardedCoins)

        assertTrue(belowTwoMinutes.awarded)
        assertEquals(1L, belowTwoMinutes.awardedCoins)

        assertTrue(exactlyTwoMinutes.awarded)
        assertEquals(2L, exactlyTwoMinutes.awardedCoins)

        assertEquals(4L, ledger.getBalance())
        assertEquals(3, ledger.getTransactions().size)
    }

    // 負の継続時間ではコインが付与されず、取引も記録されないことを検証する。
    @Test
    fun negativeDurationAwardsNoCoins() {
        val ledger = FocusCoinLedger(context)

        val result = ledger.awardCompletedSession(
            sessionId = "negative-duration",
            durationMillis = -60_000L,
            createdEpochMillis = 1_000L,
        )

        assertFalse(result.awarded)
        assertEquals(0L, result.awardedCoins)
        assertEquals(0L, result.balance)
        assertNull(result.transaction)
        assertEquals(0L, ledger.getBalance())
        assertTrue(ledger.getTransactions().isEmpty())
    }

    // 同じセッションIDへの付与は1回だけで、2回目は既存取引を返し残高が増えないことを検証する。
    @Test
    fun sameSessionIsAwardedOnlyOnce() {
        val ledger = FocusCoinLedger(context)

        val first = ledger.awardCompletedSession(
            sessionId = "same-session",
            durationMillis = 180_000L,
            createdEpochMillis = 1_000L,
        )
        val second = ledger.awardCompletedSession(
            sessionId = "same-session",
            durationMillis = 180_000L,
            createdEpochMillis = 2_000L,
        )

        assertTrue(first.awarded)
        assertEquals(3L, first.awardedCoins)

        assertFalse(second.awarded)
        assertEquals(3L, second.awardedCoins)
        assertEquals(
            "FOCUS_REWARD:same-session",
            second.transaction?.transactionId,
        )

        assertEquals(3L, ledger.getBalance())
        assertEquals(1, ledger.getTransactions().size)
    }

    // 異なるセッションの付与コインが残高に累積されることを検証する。
    @Test
    fun differentSessionsAccumulateCoins() {
        val ledger = FocusCoinLedger(context)

        ledger.awardCompletedSession(
            sessionId = "session-a",
            durationMillis = 120_000L,
            createdEpochMillis = 1_000L,
        )
        ledger.awardCompletedSession(
            sessionId = "session-b",
            durationMillis = 300_000L,
            createdEpochMillis = 2_000L,
        )

        assertEquals(7L, ledger.getBalance())
        assertEquals(2, ledger.getTransactions().size)
    }

    // 台帳インスタンスを作り直しても残高と取引が永続化されていることを検証する。
    @Test
    fun balanceSurvivesLedgerRecreation() {
        val firstLedger = FocusCoinLedger(context)

        firstLedger.awardCompletedSession(
            sessionId = "persistent-session",
            durationMillis = 240_000L,
            createdEpochMillis = 1_000L,
        )

        val recreatedLedger = FocusCoinLedger(context)

        assertEquals(4L, recreatedLedger.getBalance())
        assertEquals(1, recreatedLedger.getTransactions().size)
        assertEquals(
            "persistent-session",
            recreatedLedger
                .getTransactions()
                .single()["sessionId"],
        )
    }

    // フォーカス履歴を削除してもコイン残高と取引は消えないことを検証する。
    @Test
    fun clearingFocusHistoryDoesNotClearCoinBalance() {
        val sessionStore = FocusSessionStore(context)
        val ledger = FocusCoinLedger(context)

        val activeSession = sessionStore.beginSession(
            startedElapsedRealtime = 1_000L,
            startedEpochMillis = 10_000L,
        )
        val completedSession = sessionStore.completeActiveSession(
            endedElapsedRealtime = 121_000L,
            endedEpochMillis = 130_000L,
            reason = "DEVICE_PICKED_UP",
        )

        requireNotNull(completedSession)

        ledger.awardCompletedSession(
            sessionId = activeSession.sessionId,
            durationMillis = completedSession.durationMillis,
            createdEpochMillis = completedSession.endedEpochMillis,
        )

        assertEquals(1, sessionStore.getHistory().size)
        assertEquals(2L, ledger.getBalance())

        sessionStore.clearHistory()

        assertTrue(sessionStore.getHistory().isEmpty())
        assertEquals(2L, ledger.getBalance())
        assertEquals(1, ledger.getTransactions().size)
    }
    // 照合処理が未付与の完了セッションにだけコインを付与し、2回目の照合では再付与しないことを検証する。
    @Test
    fun reconciliationAwardsMissingCompletedSessionsOnlyOnce() {
        val sessionStore = FocusSessionStore(context)
        val ledger = FocusCoinLedger(context)

        sessionStore.beginSession(
            startedElapsedRealtime = 1_000L,
            startedEpochMillis = 10_000L,
        )
        sessionStore.completeActiveSession(
            endedElapsedRealtime = 181_000L,
            endedEpochMillis = 190_000L,
            reason = "DEVICE_PICKED_UP",
        )

        assertEquals(0L, ledger.getBalance())

        val firstReconciliation = ledger.reconcileCompletedSessions(
            sessionStore.getCompletedSessions(),
        )

        assertEquals(1, firstReconciliation.awardedSessionCount)
        assertEquals(3L, firstReconciliation.awardedCoins)
        assertEquals(3L, firstReconciliation.balance)

        val secondReconciliation = ledger.reconcileCompletedSessions(
            sessionStore.getCompletedSessions(),
        )

        assertEquals(0, secondReconciliation.awardedSessionCount)
        assertEquals(0L, secondReconciliation.awardedCoins)
        assertEquals(3L, secondReconciliation.balance)
        assertEquals(1, ledger.getTransactions().size)
    }
}