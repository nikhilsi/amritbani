// The throwaway app (com.omspark.abtrial) that ran both libraries on the emulators, Dec 28, 2026. Not part of AmritBani.
package trial
import android.app.Activity
import android.os.*
import android.util.Log
import java.io.File
import java.nio.*
import com.google.ai.edge.litert.*
import ai.onnxruntime.*
class Main : Activity() {
  private fun mem(tag: String) { val m = Debug.MemoryInfo(); Debug.getMemoryInfo(m)
    val hwm = File("/proc/self/status").readLines().filter { it.startsWith("VmHWM") || it.startsWith("RssAnon") }.joinToString(" ") { it.replace(Regex("\\s+"), " ") }
    Log.i("ABTRIAL", "$tag pss=${m.totalPss / 1024}MB privateDirty=${m.totalPrivateDirty / 1024}MB $hwm") }
  override fun onCreate(b: Bundle?) { super.onCreate(b)
    val how = intent.getStringExtra("how") ?: return; val threads = intent.getIntExtra("threads", 4)
    Thread { try { go(how, threads) } catch (e: Throwable) { Log.e("ABTRIAL", "failed $how", e) }; Log.i("ABTRIAL", "END $how") }.start() }
  private fun go(how: String, threads: Int) {
    val vocab = org.json.JSONArray(File(filesDir, "edge-vocab.json").readText()).let { a -> List(a.length()) { a.getString(it) } }
    val pcm = ByteBuffer.wrap(File(filesDir, "clip.pcm").readBytes()).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
    val x = FloatArray(480000) { pcm.get(it) / 32768f }
    mem("$how start"); var t = SystemClock.elapsedRealtime()
    val run: () -> Pair<FloatArray, Int>
    if (how == "ort") {
      val env = OrtEnvironment.getEnvironment(); val so = OrtSession.SessionOptions(); so.setIntraOpNumThreads(threads); so.setCPUArenaAllocator(false); so.setMemoryPatternOptimization(false)
      val s = env.createSession(File(filesDir, "model.int8.onnx").path, so)
      run = { OnnxTensor.createTensor(env, FloatBuffer.wrap(x), longArrayOf(1, 480000)).use { a -> OnnxTensor.createTensor(env, LongBuffer.wrap(longArrayOf(480000)), longArrayOf(1)).use { l ->
        s.run(mapOf("audio" to a, "audio_len" to l)).use { r -> val lp = r.get("log_probs").get() as OnnxTensor; val f = FloatArray(751 * 257); lp.floatBuffer.get(f); f to (r.get("out_len").get().value as LongArray)[0].toInt() } } } }
    } else {
      val o = CompiledModel.Options(Accelerator.CPU); o.cpuOptions = CompiledModel.CpuOptions(threads, null, if (how == "litecache") File(cacheDir, "xnn.cache").path else null)
      val m = CompiledModel.create(File(filesDir, "kirtan-int8.tflite").path, o); val i = m.createInputBuffers(); val u = m.createOutputBuffers()
      run = { i[0].writeFloat(x); i[1].writeInt(intArrayOf(480000)); m.run(i, u); val a = u[0].readFloat(); a to u[1].readInt()[0] }
    }
    Log.i("ABTRIAL", "$how load ${SystemClock.elapsedRealtime() - t} ms"); mem("$how loaded")
    repeat(3) { t = SystemClock.elapsedRealtime(); val (lp, n) = run(); val ms = SystemClock.elapsedRealtime() - t
      val w = StringBuilder(); var prev = -1
      for (f in 0 until n) { var best = 0; for (v in 1 until 257) if (lp[f * 257 + v] > lp[f * 257 + best]) best = v; if (best != prev && best != 256) w.append(vocab[best]); prev = best }
      Log.i("ABTRIAL", "$how run $it: $ms ms, threads $threads, frames $n, ${w.toString().replace('\u2581', ' ')}") }
    mem("$how ran")
  }
}
