package com.example.finance.daily_finance_app

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class AiVoiceOverlayActivity : Activity(), TextToSpeech.OnInitListener {
    private var speechRecognizer: SpeechRecognizer? = null
    private var tts: TextToSpeech? = null
    private var flutterEngine: FlutterEngine? = null
    private var statusView: TextView? = null
    private var answerView: TextView? = null
    private var dialog: AlertDialog? = null
    private var lastPartialQuery: String = ""
    private var isTelugu: Boolean = false
    private var engineIndex: Int = 0
    private val engines = arrayOf("local", "gemini", "grok")
    private val engineLabels = arrayOf("Local", "Gemini", "Grok")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this, this)

        flutterEngine = FlutterEngine(this).apply {
            dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(
                    FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                    "aiVoiceMain"
                )
            )
        }

        showOverlayDialog()
        authenticateAndStart()
    }

    private fun authenticateAndStart() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val builder = BiometricPrompt.Builder(this)
                .setTitle("Unlock DhanPusthak AI")
                .setSubtitle("Verify your identity to access financial data")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                builder.setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_STRONG or
                        BiometricManager.Authenticators.BIOMETRIC_WEAK or
                        BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
            } else {
                @Suppress("DEPRECATION")
                builder.setDeviceCredentialAllowed(true)
            }
            val prompt = builder.build()
            prompt.authenticate(
                CancellationSignal(),
                mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) {
                        runOnUiThread { checkMicAndListen() }
                    }
                    override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                        runOnUiThread { finish() }
                    }
                }
            )
        } else {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            if (km != null && km.isKeyguardSecure) {
                @Suppress("DEPRECATION")
                val intent = km.createConfirmDeviceCredentialIntent("Unlock DhanPusthak AI", "Verify your identity")
                if (intent != null) {
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, 1002)
                    return
                }
            }
            checkMicAndListen()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 1002) {
            if (resultCode == RESULT_OK) {
                checkMicAndListen()
            } else {
                finish()
            }
        }
    }

    private fun checkMicAndListen() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                1001
            )
        } else {
            startListening()
        }
    }

    private fun showOverlayDialog() {
        val bg = android.graphics.drawable.GradientDrawable().apply {
            setColor(android.graphics.Color.WHITE)
            cornerRadius = 48f
        }
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = bg
            setPadding(56, 48, 56, 36)
        }
        val headerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, 0, 0, 16)
        }
        val titleView = TextView(this).apply {
            text = "✨ DhanPusthak AI"
            textSize = 18f
            setTypeface(null, android.graphics.Typeface.BOLD)
            setTextColor(android.graphics.Color.parseColor("#3730A3"))
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        val langBtn = TextView(this).apply {
            text = if (isTelugu) "TE" else "EN"
            textSize = 12f
            setTypeface(null, android.graphics.Typeface.BOLD)
            setTextColor(android.graphics.Color.parseColor("#4F46E5"))
            setPadding(20, 10, 20, 10)
            setOnClickListener {
                isTelugu = !isTelugu
                text = if (isTelugu) "TE" else "EN"
                tts?.language = if (isTelugu) Locale("te", "IN") else Locale("en", "IN")
            }
        }
        val engineBtn = TextView(this).apply {
            text = engineLabels[engineIndex]
            textSize = 12f
            setTypeface(null, android.graphics.Typeface.BOLD)
            setTextColor(android.graphics.Color.parseColor("#0EA5E9"))
            setPadding(20, 10, 12, 10)
            setOnClickListener {
                engineIndex = (engineIndex + 1) % engines.size
                text = engineLabels[engineIndex]
            }
        }
        headerRow.addView(titleView)
        headerRow.addView(langBtn)
        headerRow.addView(engineBtn)
        statusView = TextView(this).apply {
            text = "Listening..."
            textSize = 15f
            setTypeface(null, android.graphics.Typeface.BOLD)
            setTextColor(android.graphics.Color.parseColor("#0F172A"))
            setPadding(0, 0, 0, 12)
        }
        answerView = TextView(this).apply {
            text = "Ask about expenses, SBI balance, card limit, EMIs, or borrowers."
            textSize = 14f
            setTextColor(android.graphics.Color.parseColor("#475569"))
            setPadding(0, 0, 0, 28)
        }
        container.addView(headerRow)
        container.addView(statusView)
        container.addView(answerView)

        dialog = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Light_Dialog_Alert)
            .setView(container)
            .setPositiveButton("🎤 Speak", null)
            .setNegativeButton("Close") { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .create()
        dialog?.window?.setBackgroundDrawable(android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT))
        dialog?.show()
        dialog?.getButton(AlertDialog.BUTTON_POSITIVE)?.setOnClickListener {
            startListening()
        }
    }

    private fun startListening() {
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            statusView?.text = "Speech recognition not available"
            return
        }
        speechRecognizer?.destroy()
        speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    statusView?.text = "Listening..."
                }
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(rmsdB: Float) {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {
                    statusView?.text = "Thinking..."
                }
                override fun onError(error: Int) {
                    val fallback = lastPartialQuery.trim()
                    if (fallback.isNotEmpty()) {
                        lastPartialQuery = ""
                        statusView?.text = "You: $fallback"
                        askFlutterAi(fallback)
                    } else {
                        statusView?.text = "Tap Speak to try again"
                    }
                }
                override fun onResults(results: Bundle?) {
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val query = matches?.firstOrNull()?.trim() ?: lastPartialQuery.trim()
                    lastPartialQuery = ""
                    if (query.isNotEmpty()) {
                        statusView?.text = "You: $query"
                        askFlutterAi(query)
                    }
                }
                override fun onPartialResults(partialResults: Bundle?) {
                    val partial = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.trim() ?: ""
                    if (partial.isNotEmpty()) {
                        lastPartialQuery = partial
                        statusView?.text = "Listening: $partial"
                    }
                }
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, if (isTelugu) "te-IN" else "en-IN")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 700L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 700L)
        }
        speechRecognizer?.startListening(intent)
    }

    private fun askFlutterAi(query: String) {
        val engine = flutterEngine ?: return
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "com.dhanpusthak.finance/ai_voice")
        channel.invokeMethod("ask", query, object : MethodChannel.Result {
            override fun success(result: Any?) {
                val answer = (result?.toString() ?: "No response").replace("**", "")
                runOnUiThread {
                    answerView?.text = answer
                    speak(answer)
                }
            }
            override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                runOnUiThread { answerView?.text = "Error: $errorMessage" }
            }
            override fun notImplemented() {}
        })
    }

    private fun speak(text: String) {
        val clean = text.replace("₹", "rupees ")
        tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, null, "ai_voice_reply")
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            tts?.language = Locale("en", "IN")
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 1001 && grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            startListening()
        } else {
            statusView?.text = "Microphone permission required"
        }
    }

    override fun onDestroy() {
        speechRecognizer?.destroy()
        tts?.stop()
        tts?.shutdown()
        flutterEngine?.destroy()
        dialog?.dismiss()
        super.onDestroy()
    }
}
