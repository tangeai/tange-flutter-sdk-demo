package com.tange.sdk.demo.hotstart

import android.os.Bundle
import com.tange.sdk.ad.hotstart.HotStartAdActivity
import com.tange.sdk.demo.R

/** Only customer styling lives in the app. Loading, closing and returning are owned by the SDK. */
class DemoHotStartAdActivity : HotStartAdActivity() {
    override fun onHotStartCreated(savedInstanceState: Bundle?) {
        setLaunchBackgroundResource(R.drawable.demo_launch_background)
        // A solid background can instead use setLaunchBackgroundColor(Color.WHITE).
        // With no override, Theme.TangeAd.HotStart's tangeAdLaunchBackground is used.
    }
}
