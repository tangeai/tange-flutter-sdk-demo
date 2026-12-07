package com.tange365.icam365

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.os.Process

/** Runs in an isolated host process so the old Flutter and ad singletons die. */
class ConfigurationRestartActivity : Activity() {
    companion object {
        const val EXTRA_PID = "previousProcessId"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val previousPid = intent.getIntExtra(EXTRA_PID, -1)
        // Not exported; the PID is supplied only by our own MainActivity.
        if (previousPid > 0 && previousPid != Process.myPid()) {
            Process.killProcess(previousPid)
        }
        startActivity(Intent.makeRestartActivityTask(ComponentName(this, MainActivity::class.java)))
        finish()
        Process.killProcess(Process.myPid())
    }
}
