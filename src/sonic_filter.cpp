#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>
#include "sonic/sonic.h"

#if defined(_WIN32)
#define EXPORT extern "C" __declspec(dllexport)
#else
#define EXPORT \
  extern "C" __attribute__((visibility("default"))) __attribute__((used))
#endif

namespace {

constexpr unsigned int kMaxScratchFrames = 4096;
constexpr unsigned int kMaxChannels = 8;

struct SonicContext {
  sonicStream stream{nullptr};
  unsigned int sampleRate{0};
  unsigned int channels{0};

  float lastPitch{1.0f};
  int lastQuality{0};
  int lastChordPitch{0};
  bool isPrimed{false};

  std::atomic<bool> pendingReset{false};
  std::atomic<int32_t> quality{0};
  std::atomic<int32_t> chordPitch{0};

  std::vector<float> scratchBuffer;

  ~SonicContext() {
    if (stream != nullptr) {
      sonicDestroyStream(stream);
      stream = nullptr;
    }
  }

  void ensureInitialized(unsigned int sr,
                         unsigned int ch,
                         bool forceReset = false) {
    if (stream != nullptr && sampleRate == sr && channels == ch &&
        !forceReset) {
      return;
    }
    const float savedPitch = lastPitch;
    const int currentQuality = quality.load(std::memory_order_acquire);
    const int currentChordPitch = chordPitch.load(std::memory_order_acquire);

    if (stream != nullptr) {
      sonicDestroyStream(stream);
    }

    sampleRate = sr;
    channels = ch;
    lastPitch = savedPitch;
    lastQuality = currentQuality;
    lastChordPitch = currentChordPitch;
    isPrimed = false;

    stream = sonicCreateStream(static_cast<int>(sr), static_cast<int>(ch));
    sonicSetPitch(stream, savedPitch);
    sonicSetSpeed(stream, 1.0f);
    sonicSetRate(stream, 1.0f);
    sonicSetQuality(stream, currentQuality);
    sonicSetChordPitch(stream, currentChordPitch);
    scratchBuffer.resize(static_cast<size_t>(kMaxScratchFrames) * ch);
  }
};

}  // namespace

EXPORT void* sonicCreateContext() {
  return new SonicContext();
}

EXPORT void sonicDestroyContext(void* contextPtr) {
  delete static_cast<SonicContext*>(contextPtr);
}

EXPORT void sonicResetContext(void* contextPtr) {
  auto* ctx = static_cast<SonicContext*>(contextPtr);
  if (ctx != nullptr) {
    ctx->pendingReset.store(true, std::memory_order_release);
  }
}

EXPORT void sonicSetContextQuality(void* contextPtr, int32_t quality) {
  auto* ctx = static_cast<SonicContext*>(contextPtr);
  if (ctx != nullptr) {
    ctx->quality.store(quality != 0 ? 1 : 0, std::memory_order_release);
  }
}

EXPORT int32_t sonicGetContextQuality(void* contextPtr) {
  auto* ctx = static_cast<SonicContext*>(contextPtr);
  return ctx != nullptr ? ctx->quality.load(std::memory_order_acquire) : 0;
}

EXPORT void sonicSetContextChordPitch(void* contextPtr, int32_t enable) {
  auto* ctx = static_cast<SonicContext*>(contextPtr);
  if (ctx != nullptr) {
    ctx->chordPitch.store(enable != 0 ? 1 : 0, std::memory_order_release);
  }
}

EXPORT int32_t sonicGetContextChordPitch(void* contextPtr) {
  auto* ctx = static_cast<SonicContext*>(contextPtr);
  return ctx != nullptr ? ctx->chordPitch.load(std::memory_order_acquire) : 0;
}

EXPORT void sonicFilterDspCallback(float* aBuffer,
                                   unsigned int aSamples,
                                   unsigned int aBufferSize,
                                   unsigned int aChannels,
                                   float aSamplerate,
                                   double aTime,
                                   const float* aParams,
                                   uint64_t aParamChangedMask,
                                   unsigned int aParamCount,
                                   void* aUserData) {
  (void)aTime;
  (void)aParamChangedMask;

  auto* ctx = static_cast<SonicContext*>(aUserData);
  if (ctx == nullptr || aParamCount < 2 || aChannels == 0 ||
      aChannels > kMaxChannels || aSamples > kMaxScratchFrames) {
    return;
  }

  const unsigned int sr = static_cast<unsigned int>(aSamplerate);
  if (sr == 0) {
    return;
  }

  const bool shouldReset =
      ctx->pendingReset.exchange(false, std::memory_order_acquire);
  ctx->ensureInitialized(sr, aChannels, shouldReset);
  if (ctx->stream == nullptr) {
    return;
  }

  const int currentQuality = ctx->quality.load(std::memory_order_acquire);
  if (currentQuality != ctx->lastQuality) {
    sonicSetQuality(ctx->stream, currentQuality);
    ctx->lastQuality = currentQuality;
  }

  const int currentChordPitch = ctx->chordPitch.load(std::memory_order_acquire);
  if (currentChordPitch != ctx->lastChordPitch) {
    sonicSetChordPitch(ctx->stream, currentChordPitch);
    ctx->lastChordPitch = currentChordPitch;
  }

  const float pitch = aParams[1];
  if (std::fabs(pitch - ctx->lastPitch) > 1e-4f) {
    sonicSetPitch(ctx->stream, pitch);
    ctx->lastPitch = pitch;
  }

  // Unity pitch bypass only when stream has no buffered samples
  if (std::fabs(pitch - 1.0f) <= 1e-4f &&
      sonicSamplesAvailable(ctx->stream) == 0) {
    ctx->isPrimed = false;
    return;
  }

  constexpr float kHeadroomGain =
      0.70710678f;  // -3 dB headroom before int16 conversion
  constexpr float kMakeupGain =
      1.41421356f;  // +3 dB makeup gain after libsonic

  float* interleaved = ctx->scratchBuffer.data();

  // 1. Planar -> Interleaved with headroom attenuation & clamping to prevent
  // int16 wrap-around
  for (unsigned int i = 0; i < aSamples; ++i) {
    for (unsigned int ch = 0; ch < aChannels; ++ch) {
      const float sample = aBuffer[ch * aBufferSize + i] * kHeadroomGain;
      interleaved[i * aChannels + ch] =
          std::max(-0.98f, std::min(0.98f, sample));
    }
  }

  // 2. Write input samples into libsonic
  sonicWriteFloatToStream(ctx->stream, interleaved, static_cast<int>(aSamples));

  const int available = sonicSamplesAvailable(ctx->stream);

  // 3. Wait until at least one full buffer is primed on startup/reset
  if (!ctx->isPrimed) {
    if (available < static_cast<int>(aSamples)) {
      for (unsigned int ch = 0; ch < aChannels; ++ch) {
        std::memset(aBuffer + ch * aBufferSize, 0, aSamples * sizeof(float));
      }
      return;
    }
    ctx->isPrimed = true;
  }

  // 4. Read up to aSamples
  const int toRead = std::min(available, static_cast<int>(aSamples));
  int readFrames = 0;
  if (toRead > 0) {
    readFrames = sonicReadFloatFromStream(ctx->stream, interleaved, toRead);
  }

  // 5. Interleaved -> Planar with makeup gain restored
  for (int i = 0; i < readFrames; ++i) {
    for (unsigned int ch = 0; ch < aChannels; ++ch) {
      aBuffer[ch * aBufferSize + i] =
          interleaved[i * aChannels + ch] * kMakeupGain;
    }
  }

  // 6. Hold last sample on transient partial frames
  if (readFrames < static_cast<int>(aSamples)) {
    for (unsigned int ch = 0; ch < aChannels; ++ch) {
      const float lastVal = (readFrames > 0)
                                ? aBuffer[ch * aBufferSize + (readFrames - 1)]
                                : 0.0f;
      for (unsigned int i = static_cast<unsigned int>(readFrames); i < aSamples;
           ++i) {
        aBuffer[ch * aBufferSize + i] = lastVal;
      }
    }
  }
}

EXPORT void* getSonicFilterCallbackPtr() {
  return reinterpret_cast<void*>(&sonicFilterDspCallback);
}
