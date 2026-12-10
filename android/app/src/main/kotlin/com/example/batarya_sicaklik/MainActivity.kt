package com.example.batarya_sicaklik

import android.Manifest
import android.content.*
import android.content.pm.PackageManager
import android.hardware.*
import android.location.LocationManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.BatteryManager
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.log10
import kotlin.math.sqrt

class MainActivity: FlutterActivity(), SensorEventListener {
    private val CHANNEL = "com.example.batarya/pro"
    private lateinit var sensorManager: SensorManager
    private var currentLux: Float = 0f
    private var currentPressure: Float = 0f
    private var hasBarometer: Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager

        sensorManager.getDefaultSensor(Sensor.TYPE_LIGHT)?.let {
            sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
        }
        sensorManager.getDefaultSensor(Sensor.TYPE_PRESSURE)?.let {
            hasBarometer = true
            sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAllData" -> result.success(collectSensorData())
                "requestPermissions" -> {
                    ActivityCompat.requestPermissions(this, arrayOf(
                        Manifest.permission.RECORD_AUDIO,
                        Manifest.permission.ACCESS_FINE_LOCATION
                    ), 101)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
        private fun collectSensorData(): Map<String, Any> {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val temp = (intent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10.0
        val voltage = intent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0) ?: 0
        val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, 0) ?: 0
        val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL

        val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        var currentUa = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)
        // Bazı cihazlarda mikroamper yerine miliamper döner, normalize et
        val currentMa = if (kotlin.math.abs(currentUa) > 20000) currentUa / 1000.0 else currentUa.toDouble()

        val altitude = getAltitude()
        val decibel = getDecibel()

        return mapOf(
            "temp" to temp,
            "voltage" to voltage,
            "level" to level,
            "isCharging" to isCharging,
            "currentMa" to currentMa,
            "lux" to currentLux.toDouble(),
            "altitude" to altitude,
            "hasBarometer" to hasBarometer,
            "decibel" to decibel
        )
    }

    private fun getAltitude(): Double {
        if (hasBarometer && currentPressure > 0) {
            return SensorManager.getAltitude(SensorManager.PRESSURE_STANDARD_ATMOSPHERE, currentPressure).toDouble()
        }
        if (ActivityCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED) {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val loc = lm.getLastKnownLocation(LocationManager.GPS_PROVIDER)
            if (loc != null && loc.hasAltitude()) return loc.altitude
        }
        return -999.0
    }

    private fun getDecibel(): Double {
        if (ActivityCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return 0.0
        return try {
            val minBuf = AudioRecord.getMinBufferSize(8000, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
            val recorder = AudioRecord(MediaRecorder.AudioSource.MIC, 8000, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, minBuf)
            val buffer = ShortArray(minBuf)
            recorder.startRecording()
            val read = recorder.read(buffer, 0, minBuf)
            recorder.stop()
            recorder.release()
            var sum = 0.0
            for (i in 0 until read) sum += buffer[i] * buffer[i]
            val rms = sqrt(sum / read)
            if (rms > 1) 20 * log10(rms) else 0.0
        } catch (e: Exception) { 0.0 }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event?.sensor?.type == Sensor.TYPE_LIGHT) currentLux = event.values[0]
        if (event?.sensor?.type == Sensor.TYPE_PRESSURE) currentPressure = event.values[0]
    }
    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
