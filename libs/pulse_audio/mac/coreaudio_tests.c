/*
 * Standalone C23 unit tests for Pulse's lock-free SPSC stereo ring buffer and CoreAudio bridge.
 *
 * Build & run:
 *   clang -std=c23 -Wall -Wextra -Werror -Ilibs/pulse_audio/mac \
 *     libs/pulse_audio/mac/coreaudio_mac.c libs/pulse_audio/mac/coreaudio_tests.c \
 *     -framework AudioToolbox -framework CoreAudio -o /tmp/coreaudio_tests && /tmp/coreaudio_tests
 */

#include "coreaudio_mac.h"

#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

static void test_normalize_ring_frames(void) {
    assert(pulse_audio_normalize_ring_frames(0u) == PULSE_AUDIO_DEFAULT_RING_FRAMES);
    assert(pulse_audio_normalize_ring_frames(1u) == PULSE_AUDIO_MIN_RING_FRAMES);
    assert(pulse_audio_normalize_ring_frames(256u) == 256u);
    assert(pulse_audio_normalize_ring_frames(257u) == 512u);
    assert(pulse_audio_normalize_ring_frames(3000u) == 4096u);
    assert(pulse_audio_normalize_ring_frames(4096u) == 4096u);
    assert(pulse_audio_normalize_ring_frames(999999u) == PULSE_AUDIO_MAX_RING_FRAMES);
}

static void test_ring_wraparound_and_partial_io(void) {
    pulse_audio_ring_t ring;
    assert(pulse_audio_ring_init(&ring, 256u));
    assert(ring.capacity == 256u);
    assert(pulse_audio_ring_buffered(&ring) == 0u);
    assert(pulse_audio_ring_underruns(&ring) == 0u);

    float in[512];
    float out[512];

    /* Fill 200 frames, read 150, then write 206 (wraps across end of 256-frame buffer). */
    for (uint32_t i = 0u; i < 200u; i++) {
        in[i * 2u] = (float)i;
        in[i * 2u + 1u] = -(float)i;
    }
    assert(pulse_audio_ring_write(&ring, in, 200u) == 200u);
    assert(pulse_audio_ring_buffered(&ring) == 200u);

    assert(pulse_audio_ring_read(&ring, out, 150u) == 150u);
    assert(pulse_audio_ring_buffered(&ring) == 50u);
    assert(pulse_audio_ring_underruns(&ring) == 0u);
    for (uint32_t i = 0u; i < 150u; i++) {
        assert(out[i * 2u] == (float)i);
        assert(out[i * 2u + 1u] == -(float)i);
    }

    /* Request 250 frames when only 206 slots are free -> partial write clamps to 206. */
    for (uint32_t i = 0u; i < 250u; i++) {
        in[i * 2u] = (float)(1000u + i);
        in[i * 2u + 1u] = (float)(2000u + i);
    }
    assert(pulse_audio_ring_write(&ring, in, 250u) == 206u);
    assert(pulse_audio_ring_buffered(&ring) == 256u);

    /* Full ring rejects further writes cleanly. */
    assert(pulse_audio_ring_write(&ring, in, 16u) == 0u);

    /* Read all 256 frames across wrap boundary and verify exact sample continuity. */
    assert(pulse_audio_ring_read(&ring, out, 256u) == 256u);
    assert(pulse_audio_ring_buffered(&ring) == 0u);
    assert(pulse_audio_ring_underruns(&ring) == 0u);
    for (uint32_t i = 0u; i < 50u; i++) {
        assert(out[i * 2u] == (float)(150u + i));
        assert(out[i * 2u + 1u] == -(float)(150u + i));
    }
    for (uint32_t i = 0u; i < 206u; i++) {
        uint32_t idx = 50u + i;
        assert(out[idx * 2u] == (float)(1000u + i));
        assert(out[idx * 2u + 1u] == (float)(2000u + i));
    }

    pulse_audio_ring_destroy(&ring);
}

static void test_ring_underrun_and_zero_fill(void) {
    pulse_audio_ring_t ring;
    assert(pulse_audio_ring_init(&ring, 256u));

    float out[128];
    for (size_t i = 0u; i < 128u; i++) {
        out[i] = 99.0f;
    }

    /* Empty read zero-fills entire buffer and increments underruns by 1. */
    assert(pulse_audio_ring_read(&ring, out, 64u) == 0u);
    assert(pulse_audio_ring_underruns(&ring) == 1u);
    for (size_t i = 0u; i < 128u; i++) {
        assert(out[i] == 0.0f);
    }

    /* Partial read copies available frames, zero-fills tail, and increments underruns. */
    float in[20];
    for (uint32_t i = 0u; i < 10u; i++) {
        in[i * 2u] = 0.25f * (float)(i + 1u);
        in[i * 2u + 1u] = -0.25f * (float)(i + 1u);
    }
    assert(pulse_audio_ring_write(&ring, in, 10u) == 10u);

    for (size_t i = 0u; i < 64u; i++) {
        out[i] = 77.0f;
    }
    assert(pulse_audio_ring_read(&ring, out, 32u) == 10u);
    assert(pulse_audio_ring_underruns(&ring) == 2u);
    for (uint32_t i = 0u; i < 10u; i++) {
        assert(out[i * 2u] == 0.25f * (float)(i + 1u));
        assert(out[i * 2u + 1u] == -0.25f * (float)(i + 1u));
    }
    for (uint32_t i = 10u; i < 32u; i++) {
        assert(out[i * 2u] == 0.0f);
        assert(out[i * 2u + 1u] == 0.0f);
    }

    pulse_audio_ring_destroy(&ring);
}

static void test_ring_u32_counter_wrap(void) {
    pulse_audio_ring_t ring;
    assert(pulse_audio_ring_init(&ring, 256u));

    /* Place cursors right before UINT32_MAX to verify unsigned modular arithmetic. */
    atomic_store_explicit(&ring.write_pos, UINT32_MAX - 10u, memory_order_relaxed);
    atomic_store_explicit(&ring.read_pos, UINT32_MAX - 10u, memory_order_relaxed);

    float in[64];
    float out[64];
    for (uint32_t i = 0u; i < 32u; i++) {
        in[i * 2u] = (float)(i + 1u);
        in[i * 2u + 1u] = -(float)(i + 1u);
    }
    assert(pulse_audio_ring_write(&ring, in, 32u) == 32u);
    assert(pulse_audio_ring_buffered(&ring) == 32u);
    assert(pulse_audio_ring_read(&ring, out, 32u) == 32u);
    assert(pulse_audio_ring_buffered(&ring) == 0u);
    for (uint32_t i = 0u; i < 32u; i++) {
        assert(out[i * 2u] == (float)(i + 1u));
        assert(out[i * 2u + 1u] == -(float)(i + 1u));
    }

    pulse_audio_ring_destroy(&ring);
}

static void test_coreaudio_lifecycle_and_guards(void) {
    /* Null handle and invalid sample-rate guards must never crash. */
    pulse_audio_close(0u);
    assert(pulse_audio_buffered(0u) == 0u);
    assert(pulse_audio_underruns(0u) == 0u);
    assert(pulse_audio_sample_rate(0u) == 0u);
    assert(pulse_audio_ring_capacity(0u) == 0u);
    assert(pulse_audio_write(0u, NULL, 0u, 64u) == 0u);
    assert(pulse_audio_open(100u, 4096u) == 0u);
    assert(pulse_audio_open(1000000u, 4096u) == 0u);

    pulse_audio_set_realtime_qos();

    /* Open real CoreAudio DefaultOutput AudioUnit when available on this host. */
    uint64_t handle = pulse_audio_open(48000u, 4096u);
    if (handle != 0u) {
        assert(pulse_audio_sample_rate(handle) == 48000u);
        assert(pulse_audio_ring_capacity(handle) == 4096u);

        float silence[128];
        memset(silence, 0, sizeof(silence));
        /* Requesting 128 frames when only 128 floats (64 stereo frames) exist clamps safely. */
        uint32_t written = pulse_audio_write(handle, silence, 128u, 128u);
        assert(written <= 64u);
        assert(written > 0u);

        pulse_audio_close(handle);
    } else {
        printf("coreaudio_tests: no active CoreAudio output device on host; lifecycle skip ok\n");
    }
}

int main(void) {
    test_normalize_ring_frames();
    test_ring_wraparound_and_partial_io();
    test_ring_underrun_and_zero_fill();
    test_ring_u32_counter_wrap();
    test_coreaudio_lifecycle_and_guards();
    printf("coreaudio_tests: ok (5/5 passed)\n");
    return 0;
}
