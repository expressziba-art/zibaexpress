package com.zibaexpress.zibaexpress_sellers

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var cameraFile: java.io.File? = null
    private var cameraUri: android.net.Uri? = null
    private var cleaning = false
    private var pending: MethodChannel.Result? = null
    private var statementResult: MethodChannel.Result? = null
    private var statementContent: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zibaexpress/seller_photo")
            .setMethodCallHandler { call, result ->
                when {
                    call.method == "backgroundRemovalAvailable" -> {
                        if (android.os.Build.VERSION.SDK_INT < 24) {
                            result.error("unsupported", "Android 7 or later required", null)
                        } else {
                            val segmenter = com.google.mlkit.vision.segmentation.subject.SubjectSegmentation.getClient(
                                com.google.mlkit.vision.segmentation.subject.SubjectSegmenterOptions.Builder().enableForegroundBitmap().build())
                            val installer = com.google.android.gms.common.moduleinstall.ModuleInstall.getClient(this)
                            installer.areModulesAvailable(segmenter).addOnSuccessListener { availability ->
                                if (availability.areModulesAvailable()) {
                                    segmenter.close(); result.success(true)
                                } else {
                                    val request = com.google.android.gms.common.moduleinstall.ModuleInstallRequest.newBuilder().addApi(segmenter).build()
                                    installer.installModules(request).addOnCompleteListener { segmenter.close() }
                                    result.success(false)
                                }
                            }.addOnFailureListener { error ->
                                segmenter.close(); result.error("model_unavailable", error.message, null)
                            }
                        }
                    }
                    call.method == "removeBackground" -> cleanProductPhoto(call.argument<ByteArray>("bytes"), result)
                    call.method == "saveStatement" -> {
                        if (statementResult != null) { result.error("busy", "Save dialog is open", null) }
                        else {
                            statementResult = result
                            statementContent = "\uFEFF" + (call.argument<String>("content") ?: "")
                            try {
                                startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "text/csv"
                                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("filename") ?: "statement.csv")
                                }, 602)
                            } catch (error: Exception) {
                                statementResult = null; statementContent = null
                                result.error("save", error.message, null)
                            }
                        }
                    }
                    call.method == "scanBarcode" -> {
                        com.google.mlkit.vision.codescanner.GmsBarcodeScanning.getClient(this).startScan()
                            .addOnSuccessListener { barcode -> result.success(barcode.rawValue) }
                            .addOnCanceledListener { result.success(null) }
                            .addOnFailureListener { error -> result.error("scanner", error.message, null) }
                    }
                    call.method == "print" -> {
                        val document = call.argument<String>("html") ?: ""
                        val title = call.argument<String>("title") ?: "ZibaExpress"
                        val view = android.webkit.WebView(this)
                        view.webViewClient = object : android.webkit.WebViewClient() {
                            override fun onPageFinished(webView: android.webkit.WebView, url: String) {
                                try {
                                    val manager = getSystemService(android.content.Context.PRINT_SERVICE) as android.print.PrintManager
                                    manager.print(title, webView.createPrintDocumentAdapter(title), null)
                                    result.success(true)
                                } catch (error: Exception) { result.error("print", error.message, null) }
                            }
                        }
                        view.loadDataWithBaseURL(null, document, "text/html", "UTF-8", null)
                    }
                    call.method != "pick" -> result.notImplemented()
                    pending != null -> result.error("busy", "Photo picker is open", null)
                    else -> {
                        val video = call.argument<Boolean>("video") == true
                        pending = result
                        try {
                            if (call.argument<Boolean>("camera") == true) {
                                val folder = java.io.File(cacheDir, "product-camera").apply { mkdirs() }
                                cameraFile = java.io.File.createTempFile("capture-", ".jpg", folder)
                                cameraUri = androidx.core.content.FileProvider.getUriForFile(this, packageName + ".camera", cameraFile!!)
                                startActivityForResult(Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE).apply {
                                    putExtra(android.provider.MediaStore.EXTRA_OUTPUT, cameraUri)
                                    addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    clipData = android.content.ClipData.newRawUri("Product photo", cameraUri)
                                }, 601)
                            } else startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = if (video) "video/*" else "image/*"
                                putExtra(Intent.EXTRA_MIME_TYPES, if (video) arrayOf("video/mp4", "video/webm") else arrayOf("image/jpeg", "image/png", "image/webp"))
                            }, 601)
                        } catch (error: Exception) {
                            pending = null
                            cameraFile?.delete(); cameraFile = null; cameraUri = null
                            result.error("picker", "Could not open photos", null)
                        }
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 602) {
            val result = statementResult ?: return
            val content = statementContent ?: ""
            statementResult = null; statementContent = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) { result.success(false); return }
            Thread {
                try {
                    val stream = contentResolver.openOutputStream(uri) ?: error("Cannot open destination")
                    stream.use { it.write(content.toByteArray(Charsets.UTF_8)) }
                    runOnUiThread { result.success(true) }
                } catch (error: Exception) { runOnUiThread { result.error("save", error.message, null) } }
            }.start()
            return
        }
        if (requestCode != 601) return
        val result = pending ?: return
        pending = null
        val captured = cameraFile
        val uri = cameraUri ?: data?.data
        cameraFile = null; cameraUri = null
        if (resultCode != Activity.RESULT_OK || uri == null) {
            captured?.delete()
            result.success(null)
            return
        }
        Thread {
            try {
                val suffix = when (contentResolver.getType(uri)) {
                    "image/jpeg" -> "jpg"
                    "image/png" -> "png"
                    "image/webp" -> "webp"
                    "video/mp4" -> "mp4"
                    "video/webm" -> "webm"
                    else -> error("Choose a JPEG, PNG or WebP photo.")
                }
                val bytes = contentResolver.openInputStream(uri)?.use { stream ->
                    val out = java.io.ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = stream.read(buffer)
                        if (count < 0) break
                        if (out.size() + count > (if (suffix == "mp4" || suffix == "webm") 26214400 else 5242880)) error("Photos: 5 MB maximum. Videos: 25 MB maximum.")
                        out.write(buffer, 0, count)
                    }
                    out.toByteArray()
                } ?: error("Could not read photo.")
                runOnUiThread { result.success(mapOf("name" to "product-photo.$suffix", "bytes" to bytes)) }
            } catch (error: Exception) {
                runOnUiThread { result.error("photo", error.message, null) }
            } finally { captured?.delete() }
        }.start()
    }
    private fun cleanProductPhoto(bytes: ByteArray?, result: MethodChannel.Result) {
        if (cleaning) { result.error("busy", "Photo processing is busy", null); return }
        if (bytes == null || bytes.size > 5242880) { result.error("photo", "Photo must be under 5 MB", null); return }
        cleaning = true
        Thread {
            var file: java.io.File? = null
            try {
                val bounds = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
                android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                if (bounds.outWidth <= 0 || bounds.outHeight <= 0 || bounds.outWidth.toLong() * bounds.outHeight > 50000000) error("Photo dimensions unsupported")
                file = java.io.File.createTempFile("segment-", ".jpg", cacheDir).apply { writeBytes(bytes) }
                val image = com.google.mlkit.vision.common.InputImage.fromFilePath(this, android.net.Uri.fromFile(file))
                val segmenter = com.google.mlkit.vision.segmentation.subject.SubjectSegmentation.getClient(
                    com.google.mlkit.vision.segmentation.subject.SubjectSegmenterOptions.Builder().enableForegroundBitmap().build())
                val temp = file
                segmenter.process(image).addOnSuccessListener { segmentation ->
                    Thread {
                        try {
                            val bitmap = segmentation.foregroundBitmap ?: error("No subject found")
                            val scale = minOf(1.0, 1600.0 / maxOf(bitmap.width, bitmap.height))
                            val resized = android.graphics.Bitmap.createScaledBitmap(bitmap, (bitmap.width * scale).toInt().coerceAtLeast(1), (bitmap.height * scale).toInt().coerceAtLeast(1), true)
                            val output = java.io.ByteArrayOutputStream()
                            resized.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, output)
                            if (output.size() > 5242880) error("Processed photo too large")
                            runOnUiThread { cleaning = false; result.success(output.toByteArray()) }
                        } catch (error: Exception) { runOnUiThread { cleaning = false; result.error("segment", error.message, null) } }
                        finally { temp?.delete(); segmenter.close() }
                    }.start()
                }.addOnFailureListener { error ->
                    cleaning = false; temp?.delete(); segmenter.close(); result.error("segment", error.message, null)
                }
            } catch (error: Exception) {
                file?.delete()
                runOnUiThread { cleaning = false; result.error("segment", error.message, null) }
            }
        }.start()
    }

}

