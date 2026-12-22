package com.example.amdait

import java.io.File
import java.time.LocalDate
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class RecurrenceTest {
    @Test
    fun agreesWithTheSharedCases() {
        val file = File(System.getProperty("amdait.fixtures"), "recurrence_cases.json")
        val cases = JSONArray(file.readText()).objects()
        assertTrue(cases.isNotEmpty())
        for (case in cases) {
            val recurrence = Recurrence(
                case.day("startDay")!!,
                case.getJSONArray("revisions").objects().map {
                    ScheduleRevision(
                        it.day("effectiveDay")!!, it.getInt("weekdays"), it.day("endDay"),
                    )
                },
                case.getJSONArray("pauses").objects().map {
                    Pause(it.day("start")!!, it.day("end"))
                },
            )
            for (expectation in case.getJSONArray("expectations").objects()) {
                assertEquals(
                    "${case.getString("name")} on ${expectation.getString("day")}",
                    expectation.getBoolean("due"),
                    recurrence.isDueOn(expectation.day("day")!!),
                )
            }
        }
    }

    private fun JSONArray.objects() = List(length()) { getJSONObject(it) }

    private fun JSONObject.day(key: String): Long? =
        if (isNull(key)) null else LocalDate.parse(getString(key)).toEpochDay()
}
