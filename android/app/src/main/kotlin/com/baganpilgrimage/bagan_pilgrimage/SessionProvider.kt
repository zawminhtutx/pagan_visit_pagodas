package com.baganpilgrimage.bagan_pilgrimage

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri

class SessionProvider : ContentProvider() {
    override fun onCreate(): Boolean = true

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor {
        val cursor = MatrixCursor(
            arrayOf("token", "email", "name", "userId", "provider", "apiBaseUrl"),
        )
        val prefs = context?.getSharedPreferences("FlutterSharedPreferences", 0) ?: return cursor
        val token = prefs.getString("flutter.auth_token", "").orEmpty()
        if (token.isNotEmpty()) {
            cursor.addRow(
                arrayOf(
                    token,
                    prefs.getString("flutter.auth_email", "").orEmpty(),
                    prefs.getString("flutter.auth_name", "").orEmpty(),
                    prefs.getString("flutter.auth_user_id", "").orEmpty(),
                    prefs.getString("flutter.auth_provider", "").orEmpty(),
                    prefs.getString("flutter.api_base_url", "").orEmpty(),
                ),
            )
        }
        return cursor
    }

    override fun getType(uri: Uri): String =
        "vnd.android.cursor.item/vnd.com.baganpilgrimage.bagan_pilgrimage.session"

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0
}
