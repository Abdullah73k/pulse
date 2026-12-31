#ifndef PULSE_AUDIO_COREAUDIO_MAC_H
#define PULSE_AUDIO_COREAUDIO_MAC_H

#include <stdatomic.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define PULSE_AUDIO_CHANNELS 2u
#define PULSE_AUDIO_DEFAULT_SAMPLE_RATE 48000u
#define PULSE_AUDIO_DEFAULT_RING_FRAMES 4096u
#define PULSE_AUDIO_MIN_RING_FRAMES 256u
#define PULSE_AUDIO_MAX_RING_FRAMES 65536u
#define PULSE_AUDIO_MIN_SAMPLE_RATE 8000u
#define PULSE_AUDIO_MAX_SAMPLE_RATE 384000u

/*
 * Lock-free single-producer / single-consumer (SPSC) interleaved stereo float ring buffer.
 *
 * Producer (Blood DSP thread) calls pulse_audio_ring_write().
 * Consumer (CoreAudio HAL real-time callback) calls pulse_audio_ring_read().
 *
 * write_pos and read_pos are monotonic stereo-frame counters that wrap naturally modulo 2^32.
 * Indices into samples[] use (pos & mask) where capacity is always a power of two.
 */
typedef struct pulse_audio_ring {
    float *samples;
    uint32_t capacity;
    uint32_t mask;
    _Alignas(64) _Atomic uint32_t write_pos;
    _Alignas(64) _Atomic uint32_t read_pos;
    _Alignas(64) _Atomic uint64_t underruns;
} pulse_audio_ring_t;

/* Pure SPSC ring operations (exposed for deterministic unit tests). */
uint32_t pulse_audio_normalize_ring_frames(uint32_t requested);
bool pulse_audio_ring_init(pulse_audio_ring_t *ring, uint32_t requested_frames);
void pulse_audio_ring_destroy(pulse_audio_ring_t *ring);
uint32_t pulse_audio_ring_write(pulse_audio_ring_t *ring, const float *src_lr, uint32_t frames);
uint32_t pulse_audio_ring_read(pulse_audio_ring_t *ring, float *dst_lr, uint32_t frames);
uint32_t pulse_audio_ring_buffered(const pulse_audio_ring_t *ring);
uint64_t pulse_audio_ring_underruns(const pulse_audio_ring_t *ring);

/* Blood FFI entry points (symbols: ["pulse_audio_*"]). */
uint64_t pulse_audio_open(uint32_t sample_rate, uint32_t ring_frames);
void pulse_audio_close(uint64_t handle);
uint32_t pulse_audio_write(uint64_t handle, const float *samples, size_t sample_count, uint32_t frames);
uint32_t pulse_audio_buffered(uint64_t handle);
uint64_t pulse_audio_underruns(uint64_t handle);
uint32_t pulse_audio_sample_rate(uint64_t handle);
uint32_t pulse_audio_ring_capacity(uint64_t handle);
void pulse_audio_set_realtime_qos(void);

#endif /* PULSE_AUDIO_COREAUDIO_MAC_H */
