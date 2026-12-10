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
    private var lightActive = false
    private var baroActive = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        hasBarometer = sensorManager.getDefaultSensor(Sensor.TYPE_PRESSURE) != null

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getBattery" -> result.success(getBatteryData())
                "setLight" -> {
                    val enable = call.argument<Boolean>("enable") ?: false
                    toggleLight(enable)
                    result.success(currentLux.toDouble())
                }
                "getLight" -> result.success(currentLux.toDouble())
                "setBaro" -> {
                    val enable = call.argument<Boolean>("enable") ?: false
                    toggleBaro(enable)
                    result.success(true)
                }
                "getAltitude" -> result.success(mapOf("alt" to getAltitude(), "baro" to hasBarometer))
                "getDecibel" -> result.success(getDecibel())
                "requestPerms" -> {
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
        private fun toggleLight(enable: Boolean) {
        val sensor = sensorManager.getDefaultSensor(Sensor.TYPE_LIGHT) ?: return
        if (enable && !lightActive) {
            sensorManager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
            lightActive = true
        } else if (!enable && lightActive) {
            sensorManager.unregisterListener(this, sensor)
            lightActive = false
        }
    }

    private fun toggleBaro(enable: Boolean) {
        val sensor = sensorManager.getDefaultSensor(Sensor.TYPE_PRESSURE) ?: return
        if (enable && !baroActive) {
            sensorManager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
            baroActive = true
        } else if (!enable && baroActive) {
            sensorManager.unregisterListener(this, sensor)
            baroActive = false
        }
    }

    private fun getBatteryData(): Map<String, Any> {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val temp = (intent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10.0
        val voltage = intent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0) ?: 0
        val level = intent?.getIntExtra(BatteryManager.EXTRA_LEVEL, 0) ?: 0
        val status = intent?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
        val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val uA = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)
        val mA = if (kotlin.math.abs(uA) > 20000) uA / 1000.0 else uA.toDouble()
        return mapOf("temp" to temp, "voltage" to voltage, "level" to level, "isCharging" to isCharging, "currentMa" to mA)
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
        if (ActivityCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return -1.0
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
