package com.example.myapp

import android.content.Context
import java.io.File
import java.io.FileOutputStream

data class RecordingMetadata(
    val keyword: String,
    val durationMs: Long,
    val filePath: String
)

class RecordingStorage(private val context: Context) {

    private val recordingsDir: File by lazy {
        File(context.filesDir, "recordings").apply { mkdirs() }
    }

    fun saveClip(keyword: String, wavBytes: ByteArray, durationMs: Long): RecordingMetadata {
        val fileName = "rec_${System.currentTimeMillis()}_${keyword.replace(" ", "_")}.wav"
        val file = File(recordingsDir, fileName)
        FileOutputStream(file).use { it.write(wavBytes) }
        return RecordingMetadata(keyword = keyword, durationMs = durationMs, filePath = file.absolutePath)
    }

    fun listAsMaps(): List<Map<String, Any>> {
        return recordingsDir.listFiles()
            ?.sortedByDescending { it.lastModified() }
            ?.map { file ->
                mapOf(
                    "name" to file.name,
                    "path" to file.absolutePath,
                    "size" to file.length(),
                    "modified" to file.lastModified()
                )
            }
            ?: emptyList()
    }
}
