package com.example.pos_2l

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private var printerBridge: PrinterBridge? = null
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        printerBridge?.onPermissionsResult(requestCode)
    }
    private val worker = Executors.newSingleThreadExecutor()
    private val latestRelease = "https://api.github.com/repos/paolo-creates/boom-parak/releases/latest"
    private val apkName = "boom-parak-android.apk"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        printerBridge = PrinterBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "boom_parak/updates")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "check" -> runInBackground(result) { releaseInfo() }
                    "install" -> {
                        val tag = call.argument<String>("tag")
                        if (tag == null) {
                            result.error("INVALID_TAG", "Missing release version.", null)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()) {
                            try {
                                startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:" + packageName)))
                                result.success("permissionRequired")
                            } catch (e: Exception) {
                                result.error("SETTINGS_ERROR", "Could not open installation settings.", null)
                            }
                        } else {
                            worker.execute {
                                try {
                                    val apk = downloadVerifiedApk(tag)
                                    runOnUiThread {
                                        try {
                                            val uri = FileProvider.getUriForFile(
                                                this, packageName + ".updates", apk)
                                            val intent = Intent(Intent.ACTION_VIEW)
                                                .setDataAndType(uri, "application/vnd.android.package-archive")
                                                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                            startActivity(intent)
                                            result.success("installerOpened")
                                        } catch (e: Exception) {
                                            result.error("INSTALL_ERROR", "Could not open the Android installer.", null)
                                        }
                                    }
                                } catch (e: Exception) {
                                    runOnUiThread { result.error("UPDATE_ERROR", e.message ?: "Update failed.", null) }
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun runInBackground(result: MethodChannel.Result, action: () -> Any) {
        worker.execute {
            try {
                val value = action()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("UPDATE_ERROR", e.message ?: "Update check failed.", null) }
            }
        }
    }

    private fun connection(address: String, api: Boolean = false): HttpURLConnection {
        var url = URL(address)
        repeat(6) {
            val host = url.host.lowercase()
            val allowed = if (api) host == "api.github.com" else
                host == "github.com" || host == "release-assets.githubusercontent.com" ||
                    host == "objects.githubusercontent.com"
            require(url.protocol == "https" && allowed) { "Unexpected download address." }
            val conn = url.openConnection() as HttpURLConnection
            conn.instanceFollowRedirects = false
            conn.connectTimeout = 15000
            conn.readTimeout = 60000
            conn.setRequestProperty("User-Agent", "Boom-Parak-Android")
            if (api) conn.setRequestProperty("Accept", "application/vnd.github+json")
            val status = conn.responseCode
            if (status in 300..399) {
                val location = conn.getHeaderField("Location")
                    ?: throw IllegalStateException("Invalid GitHub redirect.")
                conn.disconnect()
                url = URL(url, location)
            } else {
                if (status !in 200..299) {
                    conn.disconnect()
                    throw IllegalStateException(
                        if (status == 404 && api) "No public release was found."
                        else "GitHub request failed (HTTP " + status + ").")
                }
                return conn
            }
        }
        throw IllegalStateException("Too many GitHub redirects.")
    }

    private fun fetchRelease(): JSONObject {
        val conn = connection(latestRelease, true)
        return try {
            JSONObject(conn.inputStream.bufferedReader().use { it.readText() })
        } finally {
            conn.disconnect()
        }
    }

    @Suppress("DEPRECATION")
    private fun installedPackage(): PackageInfo =
        packageManager.getPackageInfo(packageName,
            if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
            else PackageManager.GET_SIGNATURES)

    private fun releaseInfo(): Map<String, Any> {
        val release = fetchRelease()
        val assets = release.getJSONArray("assets")
        var hasApk = false
        for (i in 0 until assets.length()) {
            if (assets.getJSONObject(i).optString("name") == apkName) hasApk = true
        }
        val installed = installedPackage()
        return mapOf(
            "installedVersion" to (installed.versionName ?: "0.0.0"),
            "tag" to release.getString("tag_name"),
            "notes" to release.optString("body", ""),
            "hasApk" to hasApk
        )
    }

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= 28)
            info.signingInfo?.apkContentsSigners else info.signatures
        return signatures?.map { it.toCharsString() }?.toSet() ?: emptySet()
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun downloadVerifiedApk(tag: String): File {
        val release = fetchRelease()
        require(release.getString("tag_name") == tag) { "The latest release changed. Check again." }
        val assets = release.getJSONArray("assets")
        val asset = (0 until assets.length()).map { assets.getJSONObject(it) }
            .firstOrNull { it.optString("name") == apkName }
            ?: throw IllegalStateException("The release does not contain the Android APK.")
        val address = asset.getString("browser_download_url")
        val parsed = URL(address)
        require(parsed.protocol == "https" && parsed.host == "github.com" &&
            parsed.path.startsWith("/paolo-creates/boom-parak/releases/download/")) {
            "Unexpected APK address."
        }
        val size = asset.getLong("size")
        require(size in 1..(300L * 1024 * 1024)) { "Invalid APK size." }
        val directory = File(cacheDir, "updates").apply { mkdirs() }
        val partial = File(directory, "download.part.apk")
        val apk = File(directory, apkName)
        val conn = connection(address)
        try {
            conn.inputStream.use { input ->
                partial.outputStream().use { output ->
                    val buffer = ByteArray(8192)
                    var total = 0L
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        total += count
                        require(total <= size) { "APK download exceeded its expected size." }
                        output.write(buffer, 0, count)
                    }
                    require(total == size) { "APK download was incomplete." }
                }
            }
            val flags = if (Build.VERSION.SDK_INT >= 28)
                PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
            val archive = packageManager.getPackageArchiveInfo(partial.absolutePath, flags)
                ?: throw IllegalStateException("The downloaded file is not a valid APK.")
            val installed = installedPackage()
            require(archive.packageName == packageName) { "APK belongs to a different app." }
            require(archive.versionName == tag.removePrefix("v").substringBefore("+")) {
                "The APK version does not match the release tag."
            }
            require(signers(installed).isNotEmpty() && signers(archive) == signers(installed)) {
                "APK signing key does not match the installed app."
            }
            require(versionCode(archive) > versionCode(installed)) {
                "The APK build number must be higher than the installed build."
            }
            if (apk.exists() && !apk.delete()) throw IllegalStateException("Could not replace cached APK.")
            if (!partial.renameTo(apk)) throw IllegalStateException("Could not save the APK.")
            return apk
        } finally {
            conn.disconnect()
            if (partial.exists()) partial.delete()
        }
    }

    override fun onDestroy() {
        printerBridge?.close()
        worker.shutdownNow()
        super.onDestroy()
    }
}
