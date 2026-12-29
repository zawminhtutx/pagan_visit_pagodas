package com.baganpilgrimage.bagan_pilgrimage

import android.graphics.BitmapFactory
import android.graphics.Rect
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File

/**
 * Encodes a directory of PNG frames (`frame_0000.png`, ...) into an
 * H.264 MP4 for the Yearly Recap Trip export. Uses the codec input
 * surface so frames are drawn with Canvas, no YUV conversion.
 */
object RecapVideoEncoder {
    fun encode(framesDir: String, outputPath: String, fps: Int, width: Int, height: Int) {
        val frames = File(framesDir)
            .listFiles { file -> file.name.startsWith("frame_") && file.name.endsWith(".png") }
            ?.sortedBy { it.name }
            .orEmpty()
        require(frames.isNotEmpty()) { "No recap frames" }
        require(fps > 0 && width > 0 && height > 0) { "Bad encode args" }

        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface,
            )
            setInteger(MediaFormat.KEY_BIT_RATE, 4_000_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
        }
        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        val surface = codec.createInputSurface()
        codec.start()

        val muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        val bufferInfo = MediaCodec.BufferInfo()

        fun drain(endOfStream: Boolean) {
            if (endOfStream) codec.signalEndOfInputStream()
            while (true) {
                val index = codec.dequeueOutputBuffer(bufferInfo, 10_000)
                when {
                    index == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                        if (!endOfStream) return
                    }
                    index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        check(!muxerStarted) { "Format changed twice" }
                        trackIndex = muxer.addTrack(codec.outputFormat)
                        muxer.start()
                        muxerStarted = true
                    }
                    index >= 0 -> {
                        val buffer = codec.getOutputBuffer(index)
                            ?: throw IllegalStateException("No output buffer")
                        if (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) {
                            bufferInfo.size = 0
                        }
                        if (bufferInfo.size > 0 && muxerStarted) {
                            buffer.position(bufferInfo.offset)
                            buffer.limit(bufferInfo.offset + bufferInfo.size)
                            muxer.writeSampleData(trackIndex, buffer, bufferInfo)
                        }
                        val done = bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                        codec.releaseOutputBuffer(index, false)
                        if (done) return
                    }
                }
            }
        }

        try {
            val frameDurationUs = 1_000_000L / fps
            frames.forEachIndexed { index, frame ->
                val bitmap = BitmapFactory.decodeFile(frame.absolutePath)
                    ?: throw IllegalStateException("Bad frame ${frame.name}")
                // Surface timestamps come from the post time; pace
                // the posts so presentation times step by 1/fps.
                // The first frame posts immediately.
                if (index > 0) Thread.sleep(frameDurationUs / 1000)
                val canvas = surface.lockCanvas(null)
                try {
                    canvas.drawBitmap(bitmap, null, Rect(0, 0, width, height), null)
                } finally {
                    surface.unlockCanvasAndPost(canvas)
                    bitmap.recycle()
                }
                drain(false)
            }
            drain(true)
        } finally {
            try {
                codec.stop()
            } catch (_: Exception) {
            }
            codec.release()
            surface.release()
            if (muxerStarted) {
                try {
                    muxer.stop()
                } catch (_: Exception) {
                }
            }
            muxer.release()
        }
        val out = File(outputPath)
        check(out.exists() && out.length() > 0) { "Recap encode produced no file" }
    }
}
