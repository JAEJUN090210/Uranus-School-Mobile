package com.uranus.school.student

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) createChannels()
    }

    /** 서버가 보내는 알림의 종류. 휴대폰의 설정에서도 종류마다 끌 수 있다. */
    @androidx.annotation.RequiresApi(Build.VERSION_CODES.O)
    private fun createChannels() {
        val channels = listOf(
            NotificationChannel("timetable", "시간표 변경", NotificationManager.IMPORTANCE_HIGH),
            NotificationChannel("notice", "공지", NotificationManager.IMPORTANCE_DEFAULT),
        )
        getSystemService(NotificationManager::class.java).createNotificationChannels(channels)
    }
}
