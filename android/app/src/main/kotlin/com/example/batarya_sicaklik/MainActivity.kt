package com.example.batarya_sicaklik

import android.Manifest
import android.content.*
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.hardware.*
import android.location.LocationManager
import android.media.*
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
    private var accelZ = 0f
    private var hasBarometer = false

    private var windowManager: WindowManager? = null
    private var overlayView: TextView? = null
    private var colorFilterView: View? = null
    private var overlayHandler: Handler? = null

    private var showTemp = true
    private var showWatt = true
    private var showFps = true
    private var showEta = true
    private var showDrainEta = true
    private var batCapMah = 5000.0
    private var lastFrameTime = 0L
    private var currentFps = 60
    private var tonePlaying = false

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
                "getLevel" -> result.success(mapOf("x" to accelX.toDouble(), "y" to accelY.toDouble(), "z" to accelZ.toDouble()))
                "getDecibel" -> result.success(getDecibel())
                "startAutoClean" -> {
                    val start = call.argument<Boolean>("start") ?: false
                    if (start) startAutoSweepTone() else tonePlaying = false
                    result.success(true)
                }
                "setColorFilter" -> {
                    val r = call.argument<Int>("r") ?: 0
                    val g = call.argument<Int>("g") ?: 0
                    val b = call.argument<Int>("b") ?: 0
                    val a = call.argument<Int>("a") ?: 0
                    result.success(applyScreenColorFilter(a, r, g, b))
                }
                "startOverlay" -> {
                    showTemp = call.argument<Boolean>("temp") ?: true
                    showWatt = call.argument<Boolean>("watt") ?: true
                    showFps = call.argument<Boolean>("fps") ?: true
                    showEta = call.argument<Boolean>("eta") ?: true
                    showDrainEta = call.argument<Boolean>("drain") ?: true
                    batCapMah = call.argument<Double>("cap") ?: 5000.0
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
        private fun applyScreenColorFilter(a: Int, r: Int, g: Int, b: Int): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
            return false
        }
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        colorFilterView?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        colorFilterView = null
        if (a <= 0) return true

        val v = View(this).apply { setBackgroundColor(Color.argb(a, r, g, b)) }
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )
        wm.addView(v, params)
        colorFilterView = v
        return true
    }

    private fun startAutoSweepTone() {
        if (tonePlaying) return
        tonePlaying = true
        Thread {
            val sampleRate = 44100
            val chunkSize = 2205 // 50ms paketler
            val buffer = ByteArray(chunkSize * 2)
            val track = AudioTrack(AudioManager.STREAM_MUSIC, sampleRate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT, buffer.size * 2, AudioTrack.MODE_STREAM)
            track.play()
            var phase = 0.0
            var step = 0
            while (tonePlaying && step < 300) { // 15 saniye otomatik tarama
                val progress = (step % 100) / 100.0
                val hz = 165.0 + (485.0 * progress) // 165 Hz -> 650 Hz otomatik tarama
                for (i in 0 until chunkSize) {
                    val sample = sin(phase)
                    phase += 2.0 * PI * hz / sampleRate
                    val valShort = (sample * 32767).toInt().toShort()
                    buffer[i * 2] = (valShort.toInt() and 0x00ff).toByte()
                    buffer[i * 2 + 1] = ((valShort.toInt() and 0xff00) ushr 8).toByte()
                }
                track.write(buffer, 0, buffer.size)
                step++
            }
            tonePlaying = false
            try { track.stop(); track.release() } catch (_: Exception) {}
        }.start()
    }

    private fun startFloatingOverlay(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
            return false
        }
        stopFloatingOverlay()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val tv = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 12f
            setPadding(22, 12, 22, 12)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#B80D1117"))
                cornerRadius = 22f
                setStroke(2, Color.parseColor("#88EF5350"))
            }
        }

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT, WindowManager.LayoutParams.WRAP_CONTENT,
            type, WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT
        ).apply { gravity = Gravity.TOP or Gravity.START; x = 30; y = 110 }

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
                val level = b["level"] as Int
                val ma = abs(b["currentMa"] as Double)
                val isChg = b["isCharging"] as Boolean
                val watt = (volt * ma) / 1000.0

                val parts = mutableListOf<String>()
                if (showTemp) parts.add("🌡 ${String.format("%.1f", temp)}°C")
                if (showWatt) parts.add(if (isChg) "⚡ +${String.format("%.1f", watt)}W" else "🔋 -${String.format("%.1f", watt)}W")
                if (showEta && isChg) {
                    if (ma > 50 && level < 100) {
                        val remMah = batCapMah * ((100 - level) / 100.0)
                        val mins = ((remMah / ma) * 60).toInt()
                        parts.add("⏳ Dolum: ${mins}dk")
                    } else if (level >= 100) parts.add("✅ Dolu")
                }
                if (showDrainEta && !isChg && ma > 50) {
                    val leftMah = batCapMah * (level / 100.0)
                    val leftMins = ((leftMah / ma) * 60).toInt()
                    val h = leftMins / 60
                    val m = leftMins % 60
                    parts.add(if (h > 0) "⏱ ${h}sa ${m}dk" else "⏱ ${m}dk")
                }
                if (showFps) parts.add("🎮 $currentFps FPS")

                overlayView?.text = if (parts.isEmpty()) "Panel Aktif" else parts.joinToString(" | ")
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
        if (enable) sensorManager.registerListener(this, s, SensorManager.SENSOR_DELAY_FASTEST)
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
            val rate = 44100
            val minBuf = AudioRecord.getMinBufferSize(rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
            val recorder = AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, rate, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, minBuf)
            val buffer = ShortArray(minBuf)
            recorder.startRecording()
            val read = recorder.read(buffer, 0, minBuf)
            recorder.stop()
            recorder.release()
            var sum = 0.0
            for (i in 0 until read) {
                val norm = buffer[i] / 32768.0
                sum += norm * norm
            }
            val rms = sqrt(sum / read)
            val db = if (rms > 0.00001) 20 * log10(rms) + 96.0 else 15.0
            db.coerceIn(15.0, 120.0)
        } catch (e: Exception) { 0.0 }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        when (event?.sensor?.type) {
            Sensor.TYPE_LIGHT -> currentLux = event.values[0]
            Sensor.TYPE_PRESSURE -> currentPressure = event.values[0]
            Sensor.TYPE_ACCELEROMETER -> { accelX = event.values[0]; accelY = event.values[1]; accelZ = event.values[2] }
        }
    }
    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
