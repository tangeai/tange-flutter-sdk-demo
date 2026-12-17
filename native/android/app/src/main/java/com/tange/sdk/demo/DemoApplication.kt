package com.tange.sdk.demo

import android.app.Application
import com.tange.sdk.demo.hotstart.DemoHotStart

class DemoApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        // Register lifecycle observation only. Consent and SDK initialization stay in the host UI.
        DemoHotStart.install(this)
    }
}
