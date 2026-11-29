package com.padukarezz.tvremote

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** A real Android Quick Settings tile; the system owns its placement and lifecycle. */
class PadukaRemoteTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        qsTile?.let { tile ->
            // ACTIVE means a previously selected TV exists; it does not claim
            // that a live socket is connected while this UI is in the background.
            val hasSavedDevice = getSharedPreferences("FlutterSharedPreferences", android.content.Context.MODE_PRIVATE)
                .getString("flutter.last_device_id", null)?.isNotBlank() == true
            tile.state = if (hasSavedDevice) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
            tile.label = getString(R.string.qs_tile_label)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                tile.contentDescription = if (hasSavedDevice) {
                    getString(R.string.qs_tile_description_saved)
                } else {
                    getString(R.string.qs_tile_description)
                }
            }
            tile.updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val pendingIntent = PendingIntent.getActivity(
                    this,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                startActivityAndCollapse(pendingIntent)
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(launchIntent)
            }
        } catch (_: Exception) {
            // Launch errors are not allowed to crash System UI or the application.
        }
    }
}
