package fr.popi.sept_de_depart

import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// Mise à jour en un clic (lib/mise_a_jour.dart) : numéro de la version installée,
// puis ouverture de l'écran « Installer » d'Android pour l'APK téléchargée.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.popi.sept/mise_a_jour")
            .setMethodCallHandler { appel, reponse ->
                try {
                    when (appel.method) {
                        "versionInstallee" -> {
                            val info = packageManager.getPackageInfo(packageName, 0)
                            val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode
                                       else @Suppress("DEPRECATION") info.versionCode.toLong()
                            reponse.success(code)
                        }
                        // Pendant un match, l'écran ne se met pas en veille.
                        "ecranAllume" -> {
                            val garder = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                            if (appel.arguments == true) window.addFlags(garder) else window.clearFlags(garder)
                            reponse.success(null)
                        }
                        "installer" -> reponse.success(installer(File(appel.argument<String>("chemin")!!)))
                        "partager" -> {
                            partager(File(appel.argument<String>("chemin")!!))
                            reponse.success(null)
                        }
                        else -> reponse.notImplemented()
                    }
                } catch (e: Exception) {
                    reponse.error("echec", e.toString(), null)
                }
            }
    }

    // Ouvre le menu « Partager » d'Android (LocalSend y figure) pour une copie de la partie.
    private fun partager(fichier: File) {
        val adresse = FileProvider.getUriForFile(this, "$packageName.fichiers", fichier)
        val envoi = Intent(Intent.ACTION_SEND).apply {
            type = "application/octet-stream"
            putExtra(Intent.EXTRA_STREAM, adresse)
            clipData = ClipData.newRawUri(fichier.name, adresse)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(envoi, "Envoyer la partie"))
    }

    // « autorisation » : Android demande d'abord d'autoriser l'appli à installer (une seule fois).
    private fun installer(fichier: File): String {
        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
            return "autorisation"
        }
        val adresse = FileProvider.getUriForFile(this, "$packageName.fichiers", fichier)
        startActivity(Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(adresse, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        })
        return "installation"
    }
}
