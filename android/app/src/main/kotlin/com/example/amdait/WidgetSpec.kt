package com.example.amdait

/** Which parts of a widget fit its size in dp. */
data class WidgetSpec(val list: Boolean, val narrow: Boolean, val tall: Boolean) {
    companion object {
        /** Lowest height that fits the header and a row of the list. */
        const val LIST_HEIGHT = 110
        const val WIDE_WIDTH = 180
        const val TALL_HEIGHT = 70

        fun of(width: Int, height: Int) = WidgetSpec(
            list = height >= LIST_HEIGHT,
            narrow = width < WIDE_WIDTH,
            tall = height >= TALL_HEIGHT,
        )
    }
}
