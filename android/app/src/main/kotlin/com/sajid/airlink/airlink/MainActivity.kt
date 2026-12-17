package com.sajid.airlink.airlink

import android.print.PrintAttributes
import android.print.PrintManager
import android.webkit.WebView
import android.webkit.WebViewClient

import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.PowerManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.webkit.MimeTypeMap
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val MEDIA_CHANNEL = "com.sajid.airlink/media_viewer"
    private val NOTIF_CHANNEL = "com.sajid.airlink/notifications"
    private val SHARE_CHANNEL = "com.sajid.airlink/share"
    private val CHANNEL_ID = "airlink_alerts_v1"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannel()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "openFile") {
                val path = call.argument<String>("path")
                val requestedMime = call.argument<String>("mimeType")
                if (path.isNullOrEmpty()) {
                    result.error("INVALID_PATH", "File path is empty", null)
                    return@setMethodCallHandler
                }
                try {
                    openWithSystemChooser(path, requestedMime)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("OPEN_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SHARE_CHANNEL).setMethodCallHandler { call, result ->
                        if (call.method == "shareProject") {
                val filePath = call.argument<String>("filePath")
                val text = call.argument<String>("text") ?: ""
                val title = call.argument<String>("title") ?: "Share AirLink Project"
                try {
                    shareViaSystemChooser(filePath, text, title)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("SHARE_FAILED", e.message, null)
                }
            } else if (call.method == "exportPdf") {
                val html = call.argument<String>("html") ?: ""
                val title = call.argument<String>("title") ?: "AirLink_Document"
                try {
                    exportHtmlToPdf(html, title)
                    result.success(true)
                } catch (e: Exception) {
                    result.error("PDF_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "showNotification" -> {
                    val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 100000).toInt()
                    val title = call.argument<String>("title") ?: "AirLink"
                    val body = call.argument<String>("body") ?: ""
                    try {
                        showSystemNotification(id, title, body)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("NOTIF_FAILED", e.message, null)
                    }
                }
                "showProgress" -> {
                    val id = call.argument<Int>("id") ?: 8801
                    val title = call.argument<String>("title") ?: "AirLink Transfer"
                    val body = call.argument<String>("body") ?: ""
                    val progress = call.argument<Int>("progress") ?: 0
                    val max = call.argument<Int>("max") ?: 100
                    showProgressNotification(id, title, body, progress, max)
                    result.success(true)
                }
                "cancelNotification" -> {
                    val id = call.argument<Int>("id") ?: 8801
                    cancelNotification(id)
                    result.success(true)
                }
                "setWakeLock" -> {
                    val enable = call.argument<Boolean>("enable") ?: false
                    setWakeLock(enable)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

        private var transferWakeLock: PowerManager.WakeLock? = null

    private fun setWakeLock(enable: Boolean) {
        try {
            if (enable) {
                if (transferWakeLock == null) {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    transferWakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "AirLink::TransferWakeLock")
                }
                if (transferWakeLock?.isHeld == false) {
                    transferWakeLock?.acquire(60 * 60 * 1000L) // Max 1 hour safety timeout
                }
            } else {
                if (transferWakeLock?.isHeld == true) {
                    transferWakeLock?.release()
                }
            }
        } catch (_: Exception) {}
    }

    private fun showProgressNotification(id: Int, title: String, body: String, progress: Int, max: Int) {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this, id, launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setOnlyAlertOnce(true)
            .setOngoing(progress < max)
            .setProgress(max, progress, max <= 0)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id, builder.build())
    }

    private fun cancelNotification(id: Int) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(id)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttrs = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .build()
            val channel = NotificationChannel(
                CHANNEL_ID,
                "AirLink Transfers & Messages",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Notifications for received files, offline messages, and peer connections"
                enableVibration(true)
                setSound(soundUri, audioAttrs)
            }
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    private fun showSystemNotification(id: Int, title: String, body: String) {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            id,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            .setDefaults(NotificationCompat.DEFAULT_SOUND or NotificationCompat.DEFAULT_VIBRATE)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(id, builder.build())
    }

    private fun openWithSystemChooser(filePath: String, requestedMime: String?) {
        val file = File(filePath)
        val uri: Uri = FileProvider.getUriForFile(
            this,
            "${applicationContext.packageName}.fileprovider",
            file
        )

        val ext = file.extension.lowercase()
        val detectedMime = when {
            !requestedMime.isNullOrEmpty() && requestedMime != "*/*" -> requestedMime
            ext in listOf("mp4", "mkv", "avi", "mov", "webm", "3gp", "flv", "ts") -> "video/*"
            ext in listOf("jpg", "jpeg", "png", "gif", "webp", "heic", "bmp") -> "image/*"
            ext in listOf("mp3", "wav", "aac", "m4a", "flac", "ogg", "opus") -> "audio/*"
            ext == "apk" -> "application/vnd.android.package-archive"
            ext == "pdf" -> "application/pdf"
            else -> MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
        }

        val viewIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, detectedMime)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }

        val chooser = Intent.createChooser(viewIntent, "Open with").apply {
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(chooser)
    }

    private fun shareViaSystemChooser(filePath: String?, text: String, title: String) {
        val sendIntent = Intent(Intent.ACTION_SEND)
        if (!filePath.isNullOrEmpty() && File(filePath).exists()) {
            val file = File(filePath)
            val uri: Uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.fileprovider",
                file
            )
            val mime = if (file.extension.lowercase() == "html") "text/html" else "text/plain"
            sendIntent.type = mime
            sendIntent.putExtra(Intent.EXTRA_STREAM, uri)
            sendIntent.putExtra(Intent.EXTRA_SUBJECT, title)
            if (text.isNotEmpty()) {
                sendIntent.putExtra(Intent.EXTRA_TEXT, text)
            }
            sendIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } else {
            sendIntent.type = "text/plain"
            sendIntent.putExtra(Intent.EXTRA_SUBJECT, title)
            sendIntent.putExtra(Intent.EXTRA_TEXT, text)
        }
        val chooser = Intent.createChooser(sendIntent, title).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(chooser)
    }

    private var activePrintWebView: WebView? = null

    private fun exportHtmlToPdf(html: String, title: String) {
        runOnUiThread {
            val webView = WebView(this)
            webView.settings.javaScriptEnabled = false
            webView.webViewClient = object : WebViewClient() {
                override fun onPageFinished(view: WebView?, url: String?) {
                    val printManager = getSystemService(Context.PRINT_SERVICE) as? PrintManager
                    if (printManager != null && view != null) {
                        val jobName = title.replace(Regex("[^a-zA-Z0-9_\\-]"), "_").ifEmpty { "AirLink_Doc" }
                        val printAdapter = view.createPrintDocumentAdapter(jobName)
                        printManager.print(
                            jobName,
                            printAdapter,
                            PrintAttributes.Builder()
                                .setMediaSize(PrintAttributes.MediaSize.ISO_A4)
                                .build()
                        )
                    }
                    activePrintWebView = null
                }
            }
            activePrintWebView = webView
            webView.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
        }
    }
}