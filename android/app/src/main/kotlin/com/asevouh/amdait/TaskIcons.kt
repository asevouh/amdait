package com.asevouh.amdait

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.util.Log

/** Draws the icon of a task as the app shows it. Instances cache their bitmaps. */
class TaskIcons(private val context: Context) {
    private val catalog = NativeState(context).icons
    private val bitmaps = mutableMapOf<Triple<Int, TaskKind, Int>, Bitmap>()

    fun codePoint(task: TaskItem): Int? = codePoint(catalog, task.icon, task.kind)

    /** Null when the icon or the font is unavailable. */
    fun bitmap(task: TaskItem, size: Int): Bitmap? {
        val codePoint = codePoint(task) ?: return null
        val font = font(context) ?: return null
        val glyph = String(Character.toChars(codePoint))
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = font
            textSize = size * 0.6f
        }
        if (!paint.hasGlyph(glyph)) return null
        return bitmaps.getOrPut(Triple(codePoint, task.kind, size)) {
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val tile = RectF(0f, 0f, size.toFloat(), size.toFloat())
            val fill = Paint(Paint.ANTI_ALIAS_FLAG)
            val color = context.getColor(color(task.kind))
            fill.color = context.getColor(R.color.surface)
            canvas.drawRoundRect(tile, size * 0.28f, size * 0.28f, fill)
            fill.color = color
            fill.alpha = TINT_ALPHA
            canvas.drawRoundRect(tile, size * 0.28f, size * 0.28f, fill)
            val bounds = Rect()
            paint.getTextBounds(glyph, 0, glyph.length, bounds)
            paint.color = color
            canvas.drawText(
                glyph, size / 2f - bounds.exactCenterX(), size / 2f - bounds.exactCenterY(), paint,
            )
            bitmap
        }
    }

    companion object {
        const val LARGE_PX = 96
        private const val TINT_ALPHA = 46
        private const val FONT = "flutter_assets/fonts/MaterialIcons-Regular.otf"
        private const val TAG = "TaskIcons"
        private var cachedFont: Typeface? = null

        /** [icon] is a catalog key; an unknown one falls back to the default of the kind. */
        fun codePoint(catalog: Map<String, Int>, icon: String?, kind: TaskKind): Int? =
            icon?.let { catalog[it] } ?: catalog["default:${kind.dbName}"]

        fun color(kind: TaskKind): Int = when (kind) {
            TaskKind.ESSENTIAL -> R.color.essential
            TaskKind.FLEXIBLE -> R.color.flexible
            TaskKind.ONE_TIME -> R.color.one_time
            TaskKind.GOAL -> R.color.goal
        }

        @Synchronized
        private fun font(context: Context): Typeface? = cachedFont ?: try {
            Typeface.createFromAsset(context.assets, FONT).also { cachedFont = it }
        } catch (error: RuntimeException) {
            Log.w(TAG, "Icon font is missing", error)
            null
        }
    }
}
