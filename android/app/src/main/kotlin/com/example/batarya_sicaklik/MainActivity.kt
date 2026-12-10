package com.example.batarya_sicaklik

import android.Manifest
import android.content.*
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.hardware.*
import android.location.LocationManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.net.Uri
import android.os.*
import android.provider.Settings
import android.view.*
import android.widget.TextView
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.*

class MainActivity: FlutterActivity(), SensorEventListener {
    private val CHANNEL = "com.example.batarya/pro"
    private lateinit var sensorManager: SensorManager
    private var currentLux = 0f
    private var currentPressure = 0f
    private var accelX = 0f
    private var accelY = 0f
    private var hasBarometer = false
    private var lightActive = false
    private var baroActive = false
    private var accelActive = false

    private var windowManager: WindowManager? = null
    private var overlayView: TextView? = null
    private var overlayHandler: Handler? = null
    private var showTemp = true
    private var showWatt = true
    private var showFps = true
    private var lastFrameTime = 0L
    private var currentFps = 60

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        hasBarometer = sensorManager.getDefaultSensor(Sensor.TYPE_PRESSURE) != null

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getBattery" -> result.success(getBatteryData())
                "setLight" -> { toggleSensor(Sensor.TYPE_LIGHT, call.argument<Boolean>("enable") ?: false); result.success(true) }
                "getLight" -> result.success(currentLux.toDouble())
                "setBaro" -> { toggleSensor(Sensor.TYPE_PRESSURE, call.argument<Boolean>("enable") ?: false); result.success(true) }
                "getAltitude" -> result.success(mapOf("alt" to getAltitude(), "baro" to hasBarometer))
                "setAccel" -> { toggleSensor(Sensor.TYPE_ACCELEROMETER, call.argument<Boolean>("enable") ?: false); result.success(true) }
                "getLevel" -> result.success(mapOf("x" to accelX.toDouble(), "y" to accelY.toDouble()))
                "getDecibel" -> result.success(getDecibel())
                "startOverlay" -> {
                    showTemp = call.argument<Boolean>("temp") ?: true
                    showWatt = call.argument<Boolean>("watt") ?: true
                    showFps = call.argument<Boolean>("fps") ?: true
                    result.success(startFloatingOverlay())
                }
                "stopOverlay" -> { stopFloatingOverlay(); result.success(true) }
                "requestPerms" -> {
                    ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO, Manifest.permission.ACCESS_FINE_LOCATION), 101)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
        private fun startFloatingOverlay(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))
            startActivity(intent)
            return false
        }
        stopFloatingOverlay()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val tv = TextView(this).apply {
            setTextColor(Color.GREEN)
            textSize = 13f
            setPadding(24, 14, 24, 14)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#AA0D131A"))
                cornerRadius = 24f
                setStroke(2, Color.parseColor("#6600E676"))
            }
        }

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.TOP or Gravity.START; x = 30; y = 120 }

        tv.setOnTouchListener(object : View.OnTouchListener {
            private var initX = 0; private var initY = 0; private var touchX = 0f; private var touchY = 0f
            override fun onTouch(v: View, e: MotionEvent): Boolean {
                when (e.action) {
                    MotionEvent.ACTION_DOWN -> { initX = params.x; initY = params.y; touchX = e.rawX; touchY = e.rawY; return true }
                    MotionEvent.ACTION_MOVE -> { params.x = initX + (e.rawX - touchX).toInt(); params.y = initY + (e.rawY - touchY).toInt(); windowManager?.updateViewLayout(tv, params); return true }
                }
                return false
            }
        })

        windowManager?.addView(tv, params)
        overlayView = tv
        startFpsCounter()

        overlayHandler = Handler(Looper.getMainLooper())
        val runnable = object : Runnable {
            override fun run() {
                if (overlayView == null) return
                val b = getBatteryData()
                val temp = b["temp"] as Double
                val volt = (b["voltage"] as Int) / 1000.0
                val ma = abs(b["currentMa"] as Double)
                val isChg = b["isCharging"] as Boolean
                val watt = if (isChg) (volt * ma) / 1000.0 else 0.0

                val parts = mutableListOf<String>()
                if (showTemp) parts.add("🌡 ${String.format("%.1f", temp)}°C")
                if (showWatt) parts.add(if (isChg) "⚡ ${String.format("%.1f", watt)}W" else "🔋 Boşta")
                if (showFps) parts.add("🎮 $currentFps FPS")

                overlayView?.text = if (parts.isEmpty()) "Panel Aktif" else parts.joinToString("  |  ")
                overlayHandler?.postDelayed(this, 1000)
            }
        }
        overlayHandler?.post(runnable)
        return true
    }

    private fun startFpsCounter() {
        Choreographer.getInstance().postFrameCallback(object : Choreographer.FrameCallback {
            override fun doFrame(frameTimeNanos: Long) {
                if (overlayView == null) return
                if (lastFrameTime > 0) {
                    val diff = (frameTimeNanos - lastFrameTime) / 1_000_000.0
                    if (diff > 0) currentFps = (1000.0 / diff).toInt().coerceIn(1, 144)
                }
                lastFrameTime = frameTimeNanos
                Choreographer.getInstance().postFrameCallback(this)
            }
        })
    }

    private fun stopFloatingOverlay() {
        overlayHandler?.removeCallbacksAndMessages(null)
        overlayView?.let { try { windowManager?.removeView(it) } catch (_: Exception) {} }
        overlayView = null
    }
        private fun toggleSensor(type: Int, enable: Boolean) {
        val s = sensorManager.getDefaultSensor(type) ?: return
        if (enable) sensorManager.registerListener(this, s, SensorManager.SENSOR_DELAY_UI)
        else sensorManager.unregisterListener(this, s)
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
        val mA = if (abs(uA) > 20000) uA / 1000.0 else uA.toDouble()
        return mapOf("temp" to temp, "voltage" to voltage, "level" to level, "isCharging" to isCharging, "currentMa" to mA)
    }

    private fun getAltitude(): Double {
        if (hasBarometer && currentPressure > 0) return SensorManager.getAltitude(SensorManager.PRESSURE_STANDARD_ATMOSPHERE, currentPressure).toDouble()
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
        when (event?.sensor?.type) {
            Sensor.TYPE_LIGHT -> currentLux = event.values[0]
            Sensor.TYPE_PRESSURE -> currentPressure = event.values[0]
            Sensor.TYPE_ACCELEROMETER -> { accelX = event.values[0]; accelY = event.values[1] }
        }
    }
    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
