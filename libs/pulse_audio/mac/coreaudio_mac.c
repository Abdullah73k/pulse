#include "coreaudio_mac.h"

#include <stdlib.h>
#include <string.h>

#ifdef __APPLE__
#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudio.h>
#include <pthread/qos.h>
#endif

uint32_t pulse_audio_normalize_ring_frames(uint32_t requested) {
    if (requested == 0u) {
        return PULSE_AUDIO_DEFAULT_RING_FRAMES;
    }
    if (requested <= PULSE_AUDIO_MIN_RING_FRAMES) {
        return PULSE_AUDIO_MIN_RING_FRAMES;
    }
    if (requested >= PULSE_AUDIO_MAX_RING_FRAMES) {
        return PULSE_AUDIO_MAX_RING_FRAMES;
    }
    uint32_t cap = PULSE_AUDIO_MIN_RING_FRAMES;
    while (cap < requested && cap < PULSE_AUDIO_MAX_RING_FRAMES) {
        cap <<= 1u;
    }
    return cap;
}

bool pulse_audio_ring_init(pulse_audio_ring_t *ring, uint32_t requested_frames) {
    if (ring == NULL) {
        return false;
    }
    memset(ring, 0, sizeof(*ring));
    uint32_t cap = pulse_audio_normalize_ring_frames(requested_frames);
    float *buf = (float *)calloc((size_t)cap * PULSE_AUDIO_CHANNELS, sizeof(float));
    if (buf == NULL) {
        return false;
    }
    ring->samples = buf;
    ring->capacity = cap;
    ring->mask = cap - 1u;
    atomic_init(&ring->write_pos, 0u);
    atomic_init(&ring->read_pos, 0u);
    atomic_init(&ring->underruns, 0u);
    return true;
}

void pulse_audio_ring_destroy(pulse_audio_ring_t *ring) {
    if (ring == NULL) {
        return;
    }
    free(ring->samples);
    ring->samples = NULL;
    ring->capacity = 0u;
    ring->mask = 0u;
    atomic_store_explicit(&ring->write_pos, 0u, memory_order_relaxed);
    atomic_store_explicit(&ring->read_pos, 0u, memory_order_relaxed);
    atomic_store_explicit(&ring->underruns, 0u, memory_order_relaxed);
}

uint32_t pulse_audio_ring_write(pulse_audio_ring_t *ring, const float *src_lr, uint32_t frames) {
    if (ring == NULL || ring->samples == NULL || src_lr == NULL || frames == 0u) {
        return 0u;
    }
    uint32_t w = atomic_load_explicit(&ring->write_pos, memory_order_relaxed);
    uint32_t r = atomic_load_explicit(&ring->read_pos, memory_order_acquire);
    uint32_t used = w - r;
    if (used >= ring->capacity) {
        return 0u;
    }
    uint32_t free_frames = ring->capacity - used;
    uint32_t to_write = frames < free_frames ? frames : free_frames;

    uint32_t start = w & ring->mask;
    uint32_t first = ring->capacity - start;
    if (first > to_write) {
        first = to_write;
    }
    memcpy(
        ring->samples + ((size_t)start * PULSE_AUDIO_CHANNELS),
        src_lr,
        (size_t)first * PULSE_AUDIO_CHANNELS * sizeof(float)
    );
    uint32_t second = to_write - first;
    if (second > 0u) {
        memcpy(
            ring->samples,
            src_lr + ((size_t)first * PULSE_AUDIO_CHANNELS),
            (size_t)second * PULSE_AUDIO_CHANNELS * sizeof(float)
        );
    }

    atomic_store_explicit(&ring->write_pos, w + to_write, memory_order_release);
    return to_write;
}

uint32_t pulse_audio_ring_read(pulse_audio_ring_t *ring, float *dst_lr, uint32_t frames) {
    if (dst_lr == NULL || frames == 0u) {
        return 0u;
    }
    if (ring == NULL || ring->samples == NULL) {
        memset(dst_lr, 0, (size_t)frames * PULSE_AUDIO_CHANNELS * sizeof(float));
        return 0u;
    }
    uint32_t r = atomic_load_explicit(&ring->read_pos, memory_order_relaxed);
    uint32_t w = atomic_load_explicit(&ring->write_pos, memory_order_acquire);
    uint32_t avail = w - r;
    uint32_t to_read = frames < avail ? frames : avail;

    if (to_read > 0u) {
        uint32_t start = r & ring->mask;
        uint32_t first = ring->capacity - start;
        if (first > to_read) {
            first = to_read;
        }
        memcpy(
            dst_lr,
            ring->samples + ((size_t)start * PULSE_AUDIO_CHANNELS),
            (size_t)first * PULSE_AUDIO_CHANNELS * sizeof(float)
        );
        uint32_t second = to_read - first;
        if (second > 0u) {
            memcpy(
                dst_lr + ((size_t)first * PULSE_AUDIO_CHANNELS),
                ring->samples,
                (size_t)second * PULSE_AUDIO_CHANNELS * sizeof(float)
            );
        }
        atomic_store_explicit(&ring->read_pos, r + to_read, memory_order_release);
    }

    if (to_read < frames) {
        memset(
            dst_lr + ((size_t)to_read * PULSE_AUDIO_CHANNELS),
            0,
            (size_t)(frames - to_read) * PULSE_AUDIO_CHANNELS * sizeof(float)
        );
        atomic_fetch_add_explicit(&ring->underruns, 1u, memory_order_relaxed);
    }
    return to_read;
}

uint32_t pulse_audio_ring_buffered(const pulse_audio_ring_t *ring) {
    if (ring == NULL || ring->samples == NULL) {
        return 0u;
    }
    uint32_t w = atomic_load_explicit(&ring->write_pos, memory_order_acquire);
    uint32_t r = atomic_load_explicit(&ring->read_pos, memory_order_acquire);
    return w - r;
}

uint64_t pulse_audio_ring_underruns(const pulse_audio_ring_t *ring) {
    if (ring == NULL) {
        return 0u;
    }
    return atomic_load_explicit(&ring->underruns, memory_order_relaxed);
}

#ifdef __APPLE__

typedef struct pulse_audio_stream {
    pulse_audio_ring_t ring;
    AudioComponentInstance unit;
    uint32_t sample_rate;
} pulse_audio_stream_t;

/*
 * CoreAudio real-time HAL render callback.
 * Strict RT guarantees: zero malloc, zero mutexes, zero syscalls, zero Blood calls.
 */
static OSStatus pulse_audio_render_cb(
    void *inRefCon,
    AudioUnitRenderActionFlags *ioActionFlags,
    const AudioTimeStamp *inTimeStamp,
    UInt32 inBusNumber,
    UInt32 inNumberFrames,
    AudioBufferList *ioData
) {
    (void)ioActionFlags;
    (void)inTimeStamp;
    (void)inBusNumber;

    if (inRefCon == NULL || ioData == NULL || ioData->mNumberBuffers == 0u) {
        return noErr;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)inRefCon;

    if (ioData->mNumberBuffers == 1u) {
        AudioBuffer *buf = &ioData->mBuffers[0];
        if (buf->mData == NULL || buf->mDataByteSize == 0u) {
            return noErr;
        }
        uint32_t cap_frames = (uint32_t)(buf->mDataByteSize / (PULSE_AUDIO_CHANNELS * sizeof(float)));
        uint32_t frames = inNumberFrames < cap_frames ? inNumberFrames : cap_frames;
        (void)pulse_audio_ring_read(&stream->ring, (float *)buf->mData, frames);
        return noErr;
    }

    /* Defensive fallback if a host supplies non-interleaved stereo buffers. */
    float *out_l = (float *)ioData->mBuffers[0].mData;
    float *out_r = (float *)ioData->mBuffers[1].mData;
    if (out_l == NULL || out_r == NULL) {
        return noErr;
    }
    uint32_t cap_l = (uint32_t)(ioData->mBuffers[0].mDataByteSize / sizeof(float));
    uint32_t cap_r = (uint32_t)(ioData->mBuffers[1].mDataByteSize / sizeof(float));
    uint32_t cap = cap_l < cap_r ? cap_l : cap_r;
    uint32_t remaining = inNumberFrames < cap ? inNumberFrames : cap;

    float chunk[128]; /* 64 stereo frames on stack, zero allocation */
    uint32_t offset = 0u;
    while (remaining > 0u) {
        uint32_t n = remaining < 64u ? remaining : 64u;
        (void)pulse_audio_ring_read(&stream->ring, chunk, n);
        for (uint32_t i = 0u; i < n; i++) {
            out_l[offset + i] = chunk[(size_t)i * 2u];
            out_r[offset + i] = chunk[(size_t)i * 2u + 1u];
        }
        offset += n;
        remaining -= n;
    }
    return noErr;
}

uint64_t pulse_audio_open(uint32_t sample_rate, uint32_t ring_frames) {
    uint32_t sr = sample_rate == 0u ? PULSE_AUDIO_DEFAULT_SAMPLE_RATE : sample_rate;
    if (sr < PULSE_AUDIO_MIN_SAMPLE_RATE || sr > PULSE_AUDIO_MAX_SAMPLE_RATE) {
        return 0u;
    }

    AudioComponentDescription desc = {0};
    desc.componentType = kAudioUnitType_Output;
    desc.componentSubType = kAudioUnitSubType_DefaultOutput;
    desc.componentManufacturer = kAudioUnitManufacturer_Apple;

    AudioComponent comp = AudioComponentFindNext(NULL, &desc);
    if (comp == NULL) {
        return 0u;
    }

    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)calloc(1u, sizeof(pulse_audio_stream_t));
    if (stream == NULL) {
        return 0u;
    }
    stream->sample_rate = sr;
    if (!pulse_audio_ring_init(&stream->ring, ring_frames)) {
        free(stream);
        return 0u;
    }

    OSStatus err = AudioComponentInstanceNew(comp, &stream->unit);
    if (err != noErr || stream->unit == NULL) {
        pulse_audio_ring_destroy(&stream->ring);
        free(stream);
        return 0u;
    }

    AudioStreamBasicDescription asbd = {0};
    asbd.mSampleRate = (Float64)sr;
    asbd.mFormatID = kAudioFormatLinearPCM;
    asbd.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
    asbd.mFramesPerPacket = 1u;
    asbd.mChannelsPerFrame = PULSE_AUDIO_CHANNELS;
    asbd.mBitsPerChannel = 32u;
    asbd.mBytesPerFrame = PULSE_AUDIO_CHANNELS * sizeof(float);
    asbd.mBytesPerPacket = asbd.mBytesPerFrame;

    err = AudioUnitSetProperty(
        stream->unit,
        kAudioUnitProperty_StreamFormat,
        kAudioUnitScope_Input,
        0u,
        &asbd,
        (UInt32)sizeof(asbd)
    );
    if (err != noErr) {
        AudioComponentInstanceDispose(stream->unit);
        pulse_audio_ring_destroy(&stream->ring);
        free(stream);
        return 0u;
    }

    AURenderCallbackStruct cb = {0};
    cb.inputProc = pulse_audio_render_cb;
    cb.inputProcRefCon = stream;
    err = AudioUnitSetProperty(
        stream->unit,
        kAudioUnitProperty_SetRenderCallback,
        kAudioUnitScope_Input,
        0u,
        &cb,
        (UInt32)sizeof(cb)
    );
    if (err != noErr) {
        AudioComponentInstanceDispose(stream->unit);
        pulse_audio_ring_destroy(&stream->ring);
        free(stream);
        return 0u;
    }

    err = AudioUnitInitialize(stream->unit);
    if (err != noErr) {
        AudioComponentInstanceDispose(stream->unit);
        pulse_audio_ring_destroy(&stream->ring);
        free(stream);
        return 0u;
    }

    err = AudioOutputUnitStart(stream->unit);
    if (err != noErr) {
        AudioUnitUninitialize(stream->unit);
        AudioComponentInstanceDispose(stream->unit);
        pulse_audio_ring_destroy(&stream->ring);
        free(stream);
        return 0u;
    }

    return (uint64_t)(uintptr_t)stream;
}

void pulse_audio_close(uint64_t handle) {
    if (handle == 0u) {
        return;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)(uintptr_t)handle;
    if (stream->unit != NULL) {
        (void)AudioOutputUnitStop(stream->unit);
        (void)AudioUnitUninitialize(stream->unit);
        (void)AudioComponentInstanceDispose(stream->unit);
        stream->unit = NULL;
    }
    pulse_audio_ring_destroy(&stream->ring);
    free(stream);
}

uint32_t pulse_audio_write(uint64_t handle, const float *samples, size_t sample_count, uint32_t frames) {
    if (handle == 0u || samples == NULL || frames == 0u) {
        return 0u;
    }
    uint32_t max_frames = (uint32_t)(sample_count / PULSE_AUDIO_CHANNELS);
    uint32_t clamped = frames < max_frames ? frames : max_frames;
    if (clamped == 0u) {
        return 0u;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)(uintptr_t)handle;
    return pulse_audio_ring_write(&stream->ring, samples, clamped);
}

uint32_t pulse_audio_buffered(uint64_t handle) {
    if (handle == 0u) {
        return 0u;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)(uintptr_t)handle;
    return pulse_audio_ring_buffered(&stream->ring);
}

uint64_t pulse_audio_underruns(uint64_t handle) {
    if (handle == 0u) {
        return 0u;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)(uintptr_t)handle;
    return pulse_audio_ring_underruns(&stream->ring);
}

uint32_t pulse_audio_sample_rate(uint64_t handle) {
    if (handle == 0u) {
        return 0u;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)(uintptr_t)handle;
    return stream->sample_rate;
}

uint32_t pulse_audio_ring_capacity(uint64_t handle) {
    if (handle == 0u) {
        return 0u;
    }
    pulse_audio_stream_t *stream = (pulse_audio_stream_t *)(uintptr_t)handle;
    return stream->ring.capacity;
}

void pulse_audio_set_realtime_qos(void) {
    (void)pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);
}

#else

uint64_t pulse_audio_open(uint32_t sample_rate, uint32_t ring_frames) {
    (void)sample_rate;
    (void)ring_frames;
    return 0u;
}

void pulse_audio_close(uint64_t handle) {
    (void)handle;
}

uint32_t pulse_audio_write(uint64_t handle, const float *samples, size_t sample_count, uint32_t frames) {
    (void)handle;
    (void)samples;
    (void)sample_count;
    (void)frames;
    return 0u;
}

uint32_t pulse_audio_buffered(uint64_t handle) {
    (void)handle;
    return 0u;
}

uint64_t pulse_audio_underruns(uint64_t handle) {
    (void)handle;
    return 0u;
}

uint32_t pulse_audio_sample_rate(uint64_t handle) {
    (void)handle;
    return 0u;
}

uint32_t pulse_audio_ring_capacity(uint64_t handle) {
    (void)handle;
    return 0u;
}

void pulse_audio_set_realtime_qos(void) {}

#endif
