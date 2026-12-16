#include <jni.h>
#include <whisper.h>

#include <cstring>
#include <vector>

extern "C" JNIEXPORT jlong JNICALL
Java_com_example_qso_1scribe_1app_LocalWhisper_open(
        JNIEnv *env, jobject, jstring path) {
    const char *file = env->GetStringUTFChars(path, nullptr);
    if (!file) return 0;
    auto params = whisper_context_default_params();
    params.use_gpu = false;
    auto *context = whisper_init_from_file_with_params(file, params);
    env->ReleaseStringUTFChars(path, file);
    return reinterpret_cast<jlong>(context);
}

extern "C" JNIEXPORT void JNICALL
Java_com_example_qso_1scribe_1app_LocalWhisper_close(
        JNIEnv *, jobject, jlong handle) {
    whisper_free(reinterpret_cast<whisper_context *>(handle));
}

extern "C" JNIEXPORT jobjectArray JNICALL
Java_com_example_qso_1scribe_1app_LocalWhisper_decode(
        JNIEnv *env, jobject, jlong handle, jfloatArray audio, jint threads) {
    auto *context = reinterpret_cast<whisper_context *>(handle);
    const auto length = env->GetArrayLength(audio);
    std::vector<float> samples(length);
    env->GetFloatArrayRegion(audio, 0, length, samples.data());

    auto params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    params.n_threads = threads;
    params.language = "auto";
    params.no_context = true;
    params.print_progress = false;
    params.print_realtime = false;
    params.print_timestamps = false;
    params.print_special = false;
    if (whisper_full(context, params, samples.data(), length) != 0) return nullptr;

    const auto segment_class = env->FindClass(
        "com/example/qso_scribe_app/LocalWhisper$Segment");
    if (!segment_class) return nullptr;
    const auto constructor = env->GetMethodID(segment_class, "<init>", "(JJ[B)V");
    if (!constructor) return nullptr;
    const int count = whisper_full_n_segments(context);
    auto result = env->NewObjectArray(count, segment_class, nullptr);
    if (!result) return nullptr;
    for (int i = 0; i < count; ++i) {
        const char *text = whisper_full_get_segment_text(context, i);
        const auto size = static_cast<jsize>(std::strlen(text));
        auto bytes = env->NewByteArray(size);
        if (!bytes) return nullptr;
        env->SetByteArrayRegion(bytes, 0, size, reinterpret_cast<const jbyte *>(text));
        auto segment = env->NewObject(
            segment_class, constructor,
            static_cast<jlong>(whisper_full_get_segment_t0(context, i) * 10),
            static_cast<jlong>(whisper_full_get_segment_t1(context, i) * 10),
            bytes);
        if (!segment) return nullptr;
        env->SetObjectArrayElement(result, i, segment);
        env->DeleteLocalRef(segment);
        env->DeleteLocalRef(bytes);
    }
    return result;
}
