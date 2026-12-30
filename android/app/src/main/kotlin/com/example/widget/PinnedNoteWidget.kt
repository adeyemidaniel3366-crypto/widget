package com.example.widget

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceModifier
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle

/**
 * A paper note inside the usual frame. The papers and sizes match the
 * note face in note_faces.dart.
 */
class PinnedNoteWidget : CatalogWidget("pinned_note") {
    override val alignment = Alignment.TopStart

    @Composable
    override fun Body(f: Face) {
        val palette = f.palette

        val title = f.content.optString("title").ifBlank { "NOTE" }.uppercase()
        val body = f.content.optString("body").ifBlank { "Tap to add your note" }
        // The same papers and sizes as in note_faces.dart.
        val (paper, heading, ink) = when (f.content.optString("paper")) {
            "white" -> Triple(0xFFFFFFFF, 0xFF6B655B, 0xFF1C1B19)
            "kraft" -> Triple(0xFFE0C49A, 0xFF5D4220, 0xFF2D1E0C)
            "slate" -> Triple(0xFF242830, 0xFF9EA7B8, 0xFFF1F3F7)
            else -> Triple(0xFFF6E7C1, 0xFF8A6232, 0xFF3A2A16)
        }
        val (small, large) = when (f.content.optString("textSize")) {
            "small" -> 13 to 15
            "large" -> 20 to 24
            else -> 16 to 18
        }

        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .background(Color(paper))
                .cornerRadius(16.dp)
                .padding(horizontal = 14.dp, vertical = 10.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            Column {
                Text(
                    title,
                    style = TextStyle(
                        color = ColorProvider(day = Color(heading), night = Color(heading)),
                        fontSize = 11.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                    maxLines = 1,
                )
                Spacer(GlanceModifier.height(4.dp))
                Text(
                    body,
                    style = TextStyle(
                        color = ColorProvider(day = Color(ink), night = Color(ink)),
                        fontSize = (if (f.tall) large else small).sp,
                        fontWeight = FontWeight.Bold,
                    ),
                    maxLines = if (f.tall) 6 else 4,
                )
            }
        }
    }
}
