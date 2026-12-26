package uz.so.so_standby

import android.app.Activity
import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioAttributes
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.Build
import android.view.WindowManager
import io.flutter.plugin.common.MethodChannel

/** Flashlight, white-screen brightness and the end-of-session alert for the Study page. */
class StudyTools(private val activity: Activity, private val channel: MethodChannel) {
    private val camera = activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private var torchOn = false
    private var ringtone: Ringtone? = null

    // The torch API needs no camera permission.
    private val torchId: String? by lazy {
        try {
            val withFlash = camera.cameraIdList.filter {
                camera.getCameraCharacteristics(it).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
            }
            withFlash.firstOrNull {
                camera.getCameraCharacteristics(it).get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK
            } ?: withFlash.firstOrNull()
        } catch (_: Exception) { null }
    }

    private val torchCallback = object : CameraManager.TorchCallback() {
        override fun onTorchModeChanged(cameraId: String, enabled: Boolean) = report(cameraId, enabled)
        override fun onTorchModeUnavailable(cameraId: String) = report(cameraId, false)
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "torchState" -> result.success(torchOn)
                "setTorch" -> result.success(setTorch(call.arguments == true))
                "fullBrightness" -> {
                    val attributes = activity.window.attributes
                    attributes.screenBrightness =
                        if (call.arguments == true) WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL
                        else WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                    activity.window.attributes = attributes
                    result.success(true)
                }
                "alert" -> {
                    alert(call.arguments == true)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        try {
            camera.registerTorchCallback(torchCallback, Handler(Looper.getMainLooper()))
        } catch (_: Exception) { }
    }

    private fun report(cameraId: String, enabled: Boolean) {
        if (cameraId != torchId) return
        torchOn = enabled
        channel.invokeMethod("torchChanged", enabled)
    }

    private fun setTorch(on: Boolean): Boolean {
        val id = torchId ?: return false
        return try {
            camera.setTorchMode(id, on)
            true
        } catch (_: Exception) { false }
    }

    /** Alarm usage, because StandBy Focus silences notification sounds but allows alarms. */
    @Suppress("DEPRECATION")
    private fun alert(sound: Boolean) {
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val pattern = longArrayOf(0, 350, 200, 350, 200, 500)
        try {
            val vibrator = activity.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            if (Build.VERSION.SDK_INT >= 26) vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1), attributes)
            else vibrator.vibrate(pattern, -1, attributes)
        } catch (_: Exception) { }
        if (!sound) return
        try {
            ringtone?.stop()
            ringtone = RingtoneManager.getRingtone(
                activity, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
            )?.apply {
                audioAttributes = attributes
                play()
            }
        } catch (_: Exception) { }
    }

    fun release() {
        channel.setMethodCallHandler(null)
        try { camera.unregisterTorchCallback(torchCallback) } catch (_: Exception) { }
        if (torchOn) setTorch(false)
        ringtone?.stop()
    }
}
