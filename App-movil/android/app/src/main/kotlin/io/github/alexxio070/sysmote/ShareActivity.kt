package io.github.alexxio070.sysmote

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Toast

/**
 * Recibe el texto de «Compartir con…» y abre la app. No es [MainActivity] porque Android la crearía
 * otra vez dentro de la app de origen, y solo puede haber una pantalla con el motor de [AppEngine].
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        if (intent.action == Intent.ACTION_SEND && !text.isNullOrBlank()) {
            ShareChannel.receive(text)
            startActivity(packageManager.getLaunchIntentForPackage(packageName))
        } else {
            Toast.makeText(this, "Sysmote solo admite texto y enlaces", Toast.LENGTH_LONG).show()
        }
        finish()
    }
}
