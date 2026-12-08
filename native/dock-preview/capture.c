#define _GNU_SOURCE
#include <limits.h>
#include <png.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

#include "ext-foreign-toplevel-list-v1.h"
#include "ext-image-capture-source-v1.h"
#include "ext-image-copy-capture-v1.h"

struct capture {
    const char *id;
    struct wl_shm *shm;
    struct ext_foreign_toplevel_list_v1 *list;
    struct ext_foreign_toplevel_handle_v1 *window;
    struct ext_foreign_toplevel_image_capture_source_manager_v1 *sources;
    struct ext_image_copy_capture_manager_v1 *copies;
    uint32_t width, height;
    bool argb, xrgb, constrained, failed, ready;
    uint32_t transform;
};

static void window_title(void *data, struct ext_foreign_toplevel_handle_v1 *window, const char *title) {}
static void window_app_id(void *data, struct ext_foreign_toplevel_handle_v1 *window, const char *app_id) {}
static void window_done(void *data, struct ext_foreign_toplevel_handle_v1 *window) {}

static void window_closed(void *data, struct ext_foreign_toplevel_handle_v1 *window) {
    struct capture *capture = data;
    if (capture->window == window)
        capture->window = NULL;
    ext_foreign_toplevel_handle_v1_destroy(window);
}

static void window_identifier(void *data, struct ext_foreign_toplevel_handle_v1 *window,
                              const char *id) {
    struct capture *capture = data;
    // Niri exports the same decimal identifier used by its IPC.
    if (strcmp(id, capture->id) == 0)
        capture->window = window;
}

static const struct ext_foreign_toplevel_handle_v1_listener window_listener = {
    window_closed, window_done, window_title, window_app_id, window_identifier
};

static void list_toplevel(void *data, struct ext_foreign_toplevel_list_v1 *list,
                          struct ext_foreign_toplevel_handle_v1 *window) {
    ext_foreign_toplevel_handle_v1_add_listener(window, &window_listener, data);
}

static void list_finished(void *data, struct ext_foreign_toplevel_list_v1 *list) {}

static const struct ext_foreign_toplevel_list_v1_listener list_listener = {
    list_toplevel, list_finished
};

static void registry_global(void *data, struct wl_registry *registry, uint32_t name,
                            const char *interface, uint32_t version) {
    struct capture *capture = data;
    if (strcmp(interface, wl_shm_interface.name) == 0)
        capture->shm = wl_registry_bind(registry, name, &wl_shm_interface, 1);
    else if (strcmp(interface, ext_foreign_toplevel_list_v1_interface.name) == 0) {
        capture->list = wl_registry_bind(registry, name, &ext_foreign_toplevel_list_v1_interface, 1);
        ext_foreign_toplevel_list_v1_add_listener(capture->list, &list_listener, capture);
    } else if (strcmp(interface, ext_foreign_toplevel_image_capture_source_manager_v1_interface.name) == 0)
        capture->sources = wl_registry_bind(registry, name,
            &ext_foreign_toplevel_image_capture_source_manager_v1_interface, 1);
    else if (strcmp(interface, ext_image_copy_capture_manager_v1_interface.name) == 0)
        capture->copies = wl_registry_bind(registry, name, &ext_image_copy_capture_manager_v1_interface, 1);
}

static void registry_remove(void *data, struct wl_registry *registry, uint32_t name) {}

static const struct wl_registry_listener registry_listener = {registry_global, registry_remove};

static void buffer_size(void *data, struct ext_image_copy_capture_session_v1 *session,
                        uint32_t width, uint32_t height) {
    struct capture *capture = data;
    if (capture->constrained)
        return;
    capture->width = width;
    capture->height = height;
}

static void shm_format(void *data, struct ext_image_copy_capture_session_v1 *session, uint32_t format) {
    struct capture *capture = data;
    if (capture->constrained)
        return;
    capture->argb |= format == WL_SHM_FORMAT_ARGB8888;
    capture->xrgb |= format == WL_SHM_FORMAT_XRGB8888;
}

static void dmabuf_device(void *data, struct ext_image_copy_capture_session_v1 *session,
                          struct wl_array *device) {}
static void dmabuf_format(void *data, struct ext_image_copy_capture_session_v1 *session,
                          uint32_t format, struct wl_array *modifiers) {}

static void constraints_done(void *data, struct ext_image_copy_capture_session_v1 *session) {
    ((struct capture *)data)->constrained = true;
}

static void session_stopped(void *data, struct ext_image_copy_capture_session_v1 *session) {
    ((struct capture *)data)->failed = true;
}

static const struct ext_image_copy_capture_session_v1_listener session_listener = {
    buffer_size, shm_format, dmabuf_device, dmabuf_format, constraints_done, session_stopped
};

static void frame_transform(void *data, struct ext_image_copy_capture_frame_v1 *frame,
                            uint32_t transform) {
    ((struct capture *)data)->transform = transform;
}

static void frame_damage(void *data, struct ext_image_copy_capture_frame_v1 *frame,
                         int32_t x, int32_t y, int32_t width, int32_t height) {}
static void frame_time(void *data, struct ext_image_copy_capture_frame_v1 *frame,
                       uint32_t high, uint32_t low, uint32_t nanos) {}

static void frame_ready(void *data, struct ext_image_copy_capture_frame_v1 *frame) {
    ((struct capture *)data)->ready = true;
}

static void frame_failed(void *data, struct ext_image_copy_capture_frame_v1 *frame, uint32_t reason) {
    ((struct capture *)data)->failed = true;
}

static const struct ext_image_copy_capture_frame_v1_listener frame_listener = {
    frame_transform, frame_damage, frame_time, frame_ready, frame_failed
};

static bool write_thumbnail(const uint32_t *pixels, unsigned source_width,
                            unsigned source_height, bool has_alpha,
                            unsigned max_width, unsigned max_height) {
    unsigned width = source_width, height = source_height;
    double scale = (double)max_width / width;
    if ((double)max_height / height < scale)
        scale = (double)max_height / height;
    if (scale < 1) {
        width = (unsigned)(width * scale + 0.5);
        height = (unsigned)(height * scale + 0.5);
    }
    if (!width) width = 1;
    if (!height) height = 1;

    uint8_t *rgba = malloc((size_t)width * height * 4);
    if (!rgba)
        return false;

    // Average source pixels in premultiplied space, then write straight alpha.
    for (unsigned y = 0; y < height; ++y) {
        unsigned top = (uint64_t)y * source_height / height;
        unsigned bottom = (uint64_t)(y + 1) * source_height / height;
        for (unsigned x = 0; x < width; ++x) {
            unsigned left = (uint64_t)x * source_width / width;
            unsigned right = (uint64_t)(x + 1) * source_width / width;
            uint64_t red = 0, green = 0, blue = 0, alpha = 0;
            unsigned count = (bottom - top) * (right - left);
            for (unsigned row = top; row < bottom; ++row) {
                for (unsigned column = left; column < right; ++column) {
                    uint32_t pixel = pixels[(size_t)row * source_width + column];
                    alpha += has_alpha ? pixel >> 24 : 255;
                    red += (pixel >> 16) & 255;
                    green += (pixel >> 8) & 255;
                    blue += pixel & 255;
                }
            }
            uint8_t *out = &rgba[((size_t)y * width + x) * 4];
            out[0] = alpha ? red * 255 / alpha : 0;
            out[1] = alpha ? green * 255 / alpha : 0;
            out[2] = alpha ? blue * 255 / alpha : 0;
            out[3] = alpha / count;
        }
    }

    png_image image = {.version = PNG_IMAGE_VERSION, .width = width, .height = height,
                       .format = PNG_FORMAT_RGBA};
    bool done = png_image_write_to_stdio(&image, stdout, 0, rgba, 0, NULL);
    png_image_free(&image);
    free(rgba);
    return done;
}

int main(int argc, char **argv) {
    if (argc != 4 || !argv[1][0] || strspn(argv[1], "0123456789") != strlen(argv[1]))
        return 1;
    unsigned max_width = strtoul(argv[2], NULL, 10), max_height = strtoul(argv[3], NULL, 10);
    if (!max_width || max_width > 640 || !max_height || max_height > 480)
        return 1;

    alarm(4);
    struct capture capture = {.id = argv[1]};
    struct wl_display *display = wl_display_connect(NULL);
    if (!display)
        return 1;
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, &capture);
    if (wl_display_roundtrip(display) < 0 || wl_display_roundtrip(display) < 0
        || !capture.window || !capture.shm || !capture.sources || !capture.copies)
        return 1;

    struct ext_image_capture_source_v1 *source =
        ext_foreign_toplevel_image_capture_source_manager_v1_create_source(capture.sources, capture.window);
    struct ext_image_copy_capture_session_v1 *session =
        ext_image_copy_capture_manager_v1_create_session(capture.copies, source, 0);
    ext_image_copy_capture_session_v1_add_listener(session, &session_listener, &capture);
    while (!capture.constrained && !capture.failed)
        if (wl_display_dispatch(display) < 0)
            return 1;

    const uint32_t width = capture.width, height = capture.height;
    const bool has_alpha = capture.argb;
    uint64_t bytes = (uint64_t)width * height * 4;
    if (capture.failed || !bytes || bytes > INT_MAX || (!capture.argb && !capture.xrgb))
        return 1;
    int fd = memfd_create("dock-preview", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, bytes) < 0)
        return 1;
    void *pixels = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (pixels == MAP_FAILED)
        return 1;
    struct wl_shm_pool *pool = wl_shm_create_pool(capture.shm, fd, bytes);
    struct wl_buffer *buffer = wl_shm_pool_create_buffer(pool, 0, width, height,
        width * 4, has_alpha ? WL_SHM_FORMAT_ARGB8888 : WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);

    struct ext_image_copy_capture_frame_v1 *frame = ext_image_copy_capture_session_v1_create_frame(session);
    ext_image_copy_capture_frame_v1_add_listener(frame, &frame_listener, &capture);
    ext_image_copy_capture_frame_v1_attach_buffer(frame, buffer);
    ext_image_copy_capture_frame_v1_damage_buffer(frame, 0, 0, width, height);
    ext_image_copy_capture_frame_v1_capture(frame);
    while (!capture.ready && !capture.failed)
        if (wl_display_dispatch(display) < 0)
            return 1;

    bool success = capture.ready && capture.transform == WL_OUTPUT_TRANSFORM_NORMAL
        && write_thumbnail(pixels, width, height, has_alpha, max_width, max_height);
    wl_display_disconnect(display);
    munmap(pixels, bytes);
    return success ? 0 : 1;
}
