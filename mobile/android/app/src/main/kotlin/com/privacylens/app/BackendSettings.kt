package com.privacylens.app

import android.content.Context

/**
 * Stores the backend URL on the device only (SharedPreferences).
 * Default is the local backend on the laptop, used while testing
 * over ADB / the same Wi-Fi network. The user can change it in
 * Settings to a public HTTPS URL for deployment. No URL is ever
 * hardcoded in the Flutter code; this is the single source.
 */
object BackendSettings {
    const val PREFS_NAME = "privacylens_settings"
    const val KEY_BACKEND_URL = "backendUrl"
    const val DEFAULT_URL = "http://127.0.0.1:8000"

    fun getBackendUrl(context: Context): String {
        return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_BACKEND_URL, DEFAULT_URL) ?: DEFAULT_URL
    }

    /** Returns the stored (normalised) URL, or null if invalid. */
    fun setBackendUrl(context: Context, url: String): String? {
        val trimmed = url.trim().trimEnd('/')
        if (!trimmed.startsWith("http://") && !trimmed.startsWith("https://")) {
            return null
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_BACKEND_URL, trimmed)
            .apply()
        return trimmed
    }
}
