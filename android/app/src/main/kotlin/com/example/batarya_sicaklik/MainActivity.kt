package com.example.batarya_sicaklik

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.example.batarya/sensor"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                private var receiver: BroadcastReceiver? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    receiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context?, intent: Intent?) {
                            if (intent == null) return

                            val tempRaw = intent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0)
                            val tempCelsius = tempRaw / 10.0

                            val voltage = intent.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0)
                            val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
                            val healthInt = intent.getIntExtra(BatteryManager.EXTRA_HEALTH, BatteryManager.BATTERY_HEALTH_UNKNOWN)

                            val batteryManager = context?.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
                            val currentNow = batteryManager?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW) ?: 0
                            // Mikroamper değerini miliampere (mA) çevir
                            val currentMa = currentNow / 1000

                            val healthText = when (healthInt) {
                                BatteryManager.BATTERY_HEALTH_GOOD -> "İyi"
                                BatteryManager.BATTERY_HEALTH_OVERHEAT -> "Aşırı Isınma!"
                                BatteryManager.BATTERY_HEALTH_DEAD -> "Ölü"
                                BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "Yüksek Voltaj"
                                else -> "Bilinmiyor"
                            }

                            val data = mapOf(
                                "temperature" to tempCelsius,
                                "voltage" to voltage,
                                "level" to level,
                                "currentMa" to currentMa,
                                "health" to healthText
                            )
                            events?.success(data)
                        }
                    }
                    val filter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
                    val initialIntent = registerReceiver(receiver, filter)
                    if (initialIntent != null) {
                        receiver?.onReceive(applicationContext, initialIntent)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    if (receiver != null) {
                        unregisterReceiver(receiver)
                        receiver = null
                    }
                }
            }
        )
    }
}
