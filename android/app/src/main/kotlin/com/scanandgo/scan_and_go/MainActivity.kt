package com.scanandgo.scan_and_go

import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun createFlutterFragment(): FlutterFragment {
        return super.createFlutterFragment().apply {
            // Samsung Galaxy / Exynos cihazlarda ilk frame çizimindeki
            // OnPreDrawListener kilidini (siyah ekranda kalma bug'ını) engelle
            requireArguments().putBoolean("should_delay_first_android_view_draw", false)
        }
    }
}
