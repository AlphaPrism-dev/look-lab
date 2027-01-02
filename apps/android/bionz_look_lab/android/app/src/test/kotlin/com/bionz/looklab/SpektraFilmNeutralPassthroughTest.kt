package com.bionz.looklab

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.abs
import kotlin.math.pow

class SpektraFilmNeutralPassthroughTest {

    private fun srgbByteToLin(v: Int): Float {
        val c = v / 255.0
        return (if (c <= 0.04045) c / 12.92 else ((c + 0.055) / 1.055).pow(2.4)).toFloat()
    }

    @Test
    fun firstBuiltinPresetIsCleanNeutral() {
        val first = LookPresetStore.BUILTIN_PRESETS.first()
        assertEquals("builtin_neutral", first.id)
        assertEquals("Neutral", first.name)
        assertEquals("neutral", first.stockId)
        assertEquals("neutral_scan", first.paperId)
        assertEquals(0, first.dirCouplers)
        assertEquals(0, first.halation)
        assertEquals(0, first.grain)
        assertEquals(0, first.exposure)
        assertEquals(0, first.contrast)
        assertEquals(0, first.fade)
    }

    @Test
    fun neutralJpegIsBitExactPassthroughAcrossFullRgbGamut() {
        val neutral = LookPresetStore.BUILTIN_PRESETS.first()
        val samples = buildList {
            for (v in 0..255) {
                add(Triple(v, v, v))
            }
            add(Triple(255, 0, 0))
            add(Triple(0, 255, 0))
            add(Triple(0, 0, 255))
            add(Triple(255, 255, 0))
            add(Triple(0, 255, 255))
            add(Triple(255, 0, 255))
            add(Triple(255, 240, 220))
            add(Triple(230, 175, 145))
            add(Triple(255, 105, 130))
            add(Triple(80, 140, 60))
            add(Triple(245, 230, 120))
        }
        val n = samples.size
        val r = FloatArray(n) { srgbByteToLin(samples[it].first) }
        val g = FloatArray(n) { srgbByteToLin(samples[it].second) }
        val b = FloatArray(n) { srgbByteToLin(samples[it].third) }

        val out = SpektraFilmEngine.renderLinearPixels(r, g, b, n, 1, neutral, fromTrueRaw = false)
        for (i in 0 until n) {
            val (er, eg, eb) = samples[i]
            val ar = (out[i] ushr 16) and 0xFF
            val ag = (out[i] ushr 8) and 0xFF
            val ab = out[i] and 0xFF
            assertEquals("R mismatch at sample $i ($er,$eg,$eb)", er, ar)
            assertEquals("G mismatch at sample $i ($er,$eg,$eb)", eg, ag)
            assertEquals("B mismatch at sample $i ($er,$eg,$eb)", eb, ab)
        }
    }

    @Test
    fun neutralJpegOverexposurePreservesHueCleanly() {
        val boosted = LookPresetStore.BUILTIN_PRESETS.first().copy(exposure = 50) // +1 EV (2x linear)
        // Reddish highlight (0.8, 0.4, 0.2) -> after 2x EV = (1.6, 0.8, 0.4) -> hue-scaled to (1.0, 0.5, 0.25)
        val out = SpektraFilmEngine.renderLinearPixels(
            floatArrayOf(0.8f),
            floatArrayOf(0.4f),
            floatArrayOf(0.2f),
            1,
            1,
            boosted,
            fromTrueRaw = false
        )
        val r = (out[0] ushr 16) and 0xFF
        val g = (out[0] ushr 8) and 0xFF
        val b = out[0] and 0xFF
        // Expected linear (1.0, 0.5, 0.25) -> sRGB (~255, ~188, ~137)
        assertEquals(255, r)
        assertTrue("G should stay near 188 (hue preserved), got $g", abs(g - 188) <= 2)
        assertTrue("B should stay near 137 (hue preserved), got $b", abs(b - 137) <= 2)
    }

    @Test
    fun neutralRawPreservesHighlightShoulderAboveOne() {
        val neutral = LookPresetStore.BUILTIN_PRESETS.first()
        val linVals = floatArrayOf(0.18f, 0.50f, 1.0f, 2.0f, 4.0f)
        val out = SpektraFilmEngine.renderLinearPixels(
            linVals.copyOf(), linVals.copyOf(), linVals.copyOf(),
            linVals.size, 1, neutral, fromTrueRaw = true
        )
        val lumaBytes = out.map { (it ushr 16) and 0xFF }
        // 14-bit RAW must keep smooth separation above 1.0 rather than clipping 1.0/2.0/4.0 identically
        assertTrue(
            "RAW highlights should stay strictly rising: $lumaBytes",
            lumaBytes[2] < lumaBytes[3] && lumaBytes[3] < lumaBytes[4]
        )
        assertTrue("RAW 1.0 should roll off below 255: ${lumaBytes[2]}", lumaBytes[2] < 245)
        // Mid-gray 0.18 linear stays faithful (~118 sRGB)
        assertTrue("RAW 0.18 mid-gray should stay ~118: ${lumaBytes[0]}", abs(lumaBytes[0] - 118) <= 2)
    }
}
