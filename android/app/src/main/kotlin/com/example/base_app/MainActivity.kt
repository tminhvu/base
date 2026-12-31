package com.example.base_app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs

class MainActivity : FlutterActivity() {
    private var hasWindowOfApp = false

    override fun onCreate(savedInstanceState: Bundle?) {
        dropLaunchWhenRebuilt(savedInstanceState)
        super.onCreate(savedInstanceState)
    }

    /**
     * Android keeps the intent an activity was started with, such as a tap on a
     * notification, and hands it over again when it builds the activity anew
     * after its process died, or opens it from Recents. That is no new tap, and
     * the plugins would open its target again. So the activity starts as from
     * the launcher then. A tap given now comes through [onNewIntent].
     */
    private fun dropLaunchWhenRebuilt(savedInstanceState: Bundle?) {
        val isFromHistory =
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !isFromHistory) return
        intent = Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .setFlags(intent.flags)
    }

    /**
     * Not what the launching intent says, as Flutter has it: any app can start
     * this one, and a name that is no such mode stops it in [onCreate].
     */
    override fun getBackgroundMode(): FlutterActivityLaunchConfigs.BackgroundMode =
        FlutterActivityLaunchConfigs.BackgroundMode.opaque

    /**
     * No other app picks the page this one opens on by naming a route either.
     * With none, a deep link the app declares still opens its own page.
     */
    override fun getInitialRoute(): String? = null

    /**
     * Turns the window behind the app from the splash's color to the app's own
     * ground, which shows at odd moments, as when the keyboard goes. A little
     * later than the first frame, to stay clear of its handing over.
     */
    override fun onFlutterUiDisplayed() {
        super.onFlutterUiDisplayed()
        if (hasWindowOfApp) return
        hasWindowOfApp = true
        window.decorView.postDelayed(
            { window.setBackgroundDrawableResource(R.color.window_background) },
            WINDOW_BACKGROUND_DELAY_MS,
        )
    }

    private companion object {
        const val WINDOW_BACKGROUND_DELAY_MS = 500L
    }
}
