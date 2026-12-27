package com.baganpilgrimage.bagan_pilgrimage

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

object VideoTrim {
    fun trim(inputPath: String, outputPath: String, startMs: Long, endMs: Long) {
        require(endMs > startMs) { "Invalid trim range" }
        val extractor = MediaExtractor()
        extractor.setDataSource(inputPath)
        val muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        val trackMap = HashMap<Int, Int>()
        try {
            for (index in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(index)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (!mime.startsWith("video/") && !mime.startsWith("audio/")) continue
                extractor.selectTrack(index)
                trackMap[index] = muxer.addTrack(format)
            }
            if (trackMap.isEmpty()) {
                throw IllegalStateException("No audio or video tracks")
            }
            muxer.start()
            val startUs = startMs * 1000
            val endUs = endMs * 1000
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            val buffer = ByteBuffer.allocate(1024 * 1024)
            val info = MediaCodec.BufferInfo()
            while (true) {
                val track = extractor.sampleTrackIndex
                if (track < 0) break
                val time = extractor.sampleTime
                if (time < 0 || time > endUs) break
                val muxIndex = trackMap[track]
                if (muxIndex == null || time < startUs) {
                    extractor.advance()
                    continue
                }
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                info.offset = 0
                info.size = size
                info.presentationTimeUs = time - startUs
                info.flags = extractor.sampleFlags
                muxer.writeSampleData(muxIndex, buffer, info)
                extractor.advance()
            }
            muxer.stop()
        } finally {
            try {
                muxer.release()
            } catch (_: Exception) {
            }
            extractor.release()
            val out = File(outputPath)
            if (!out.exists() || out.length() < 64) {
                out.delete()
                throw IllegalStateException("Trimmed video was empty")
            }
        }
    }
}
