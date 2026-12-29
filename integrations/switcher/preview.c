// One foreign toplevel, one frame. Do not fall back to a whole-output source.
#define _GNU_SOURCE
#include "ext-foreign-toplevel-list.h"
#include "ext-image-capture-source.h"
#include "ext-image-copy-capture.h"
#include <png.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

typedef struct ext_image_copy_capture_session_v1 Session;
typedef struct ext_image_copy_capture_frame_v1 Frame;
typedef struct ext_foreign_toplevel_handle_v1 Handle;
typedef struct ext_foreign_toplevel_list_v1 List;
static struct wl_shm *shm;
static struct ext_image_copy_capture_manager_v1 *manager;
static struct ext_foreign_toplevel_image_capture_source_manager_v1 *sources;
static const char *wanted;
static Handle *window;
static uint32_t width, height;
static bool argb, xrgb, complete;
static unsigned char *pixels;

static void data_url(const unsigned char *png, size_t n) {
  static const char digits[] =
      "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  fputs("data:image/png;base64,", stdout);
  for (size_t i = 0; i < n; i += 3) {
    unsigned v = (unsigned)png[i] << 16;
    if (i + 1 < n)
      v |= (unsigned)png[i + 1] << 8;
    if (i + 2 < n)
      v |= png[i + 2];
    putchar(digits[v >> 18]);
    putchar(digits[(v >> 12) & 63]);
    putchar(i + 1 < n ? digits[(v >> 6) & 63] : '=');
    putchar(i + 2 < n ? digits[v & 63] : '=');
  }
  putchar('\n');
}

// Average premultiplied samples, then convert to straight alpha for libpng.
static int encode(void) {
  unsigned w = width, h = height;
  if (w > 440 || h > 280) {
    if (w * 280 >= h * 440) {
      w = 440;
      h = (height * w + width / 2) / width;
      if (!h)
        h = 1;
    } else {
      h = 280;
      w = (width * h + height / 2) / height;
      if (!w)
        w = 1;
    }
  }
  unsigned char *thumb = malloc(w * h * 4);
  if (!thumb)
    return 1;
  for (unsigned y = 0; y < h; ++y) {
    unsigned top = y * height / h, bottom = (y + 1) * height / h;
    for (unsigned x = 0; x < w; ++x) {
      unsigned left = x * width / w, right = (x + 1) * width / w;
      unsigned sums[4] = {0};
      for (unsigned row = top; row < bottom; ++row) {
        const unsigned char *p = pixels + (row * width + left) * 4;
        for (unsigned col = left; col < right; ++col, p += 4) {
          for (int c = 0; c < 3; ++c)
            sums[c] += p[c];
          sums[3] += argb ? p[3] : 255;
        }
      }
      unsigned char *dst = thumb + (y * w + x) * 4;
      for (int c = 0; c < 3; ++c) {
        unsigned v = sums[3] ? sums[c] * 255 / sums[3] : 0;
        dst[c] = v > 255 ? 255 : v;
      }
      dst[3] = sums[3] / ((bottom - top) * (right - left));
    }
  }
  png_image image = {.version = PNG_IMAGE_VERSION,
                     .width = w,
                     .height = h,
                     .format = PNG_FORMAT_BGRA,
                     .flags = PNG_IMAGE_FLAG_FAST};
  size_t n = PNG_IMAGE_PNG_SIZE_MAX(image);
  unsigned char *png = malloc(n);
  bool ok =
      png && png_image_write_to_memory(&image, png, &n, 0, thumb, 0, NULL);
  if (ok)
    data_url(png, n);
  free(png);
  png_image_free(&image);
  free(thumb);
  return !ok || fflush(stdout) == EOF || ferror(stdout);
}

static void ready(void *data, Frame *f) { complete = true; }
static void failed(void *d, Frame *f, uint32_t reason) { exit(3); }
static void transform(void *d, Frame *f, uint32_t t) {
  if (t != WL_OUTPUT_TRANSFORM_NORMAL)
    exit(3);
}
static void damage(void *d, Frame *f, int x, int y, int w, int h) {}
static void presentation(void *d, Frame *f, uint32_t a, uint32_t b,
                         uint32_t c) {}
static const struct ext_image_copy_capture_frame_v1_listener frames = {
    transform, damage, presentation, ready, failed};

static void size(void *d, Session *s, uint32_t w, uint32_t h) {
  if (pixels)
    exit(3); // A resize invalidates the pending frame.
  width = w;
  height = h;
}
static void format(void *d, Session *s, uint32_t v) {
  if (v == WL_SHM_FORMAT_ARGB8888)
    argb = true;
  if (v == WL_SHM_FORMAT_XRGB8888)
    xrgb = true;
}
static void device(void *d, Session *s, struct wl_array *a) {}
static void dma(void *d, Session *s, uint32_t v, struct wl_array *a) {}
static void done(void *d, Session *s) {
  if (pixels || (!argb && !xrgb) || !width || !height || width > 8192 ||
      height > 8192 || width * height > 4096 * 4096)
    exit(3);
  size_t bytes = width * height * 4;
  int fd = memfd_create("hoshira-preview", MFD_CLOEXEC);
  if (fd < 0 || ftruncate(fd, bytes))
    exit(3);
  pixels = mmap(NULL, bytes, PROT_READ, MAP_SHARED, fd, 0);
  if (pixels == MAP_FAILED)
    exit(3);
  struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, bytes);
  close(fd);
  if (!pool)
    exit(3);
  struct wl_buffer *buffer = wl_shm_pool_create_buffer(
      pool, 0, width, height, width * 4,
      argb ? WL_SHM_FORMAT_ARGB8888 : WL_SHM_FORMAT_XRGB8888);
  wl_shm_pool_destroy(pool);
  Frame *frame = ext_image_copy_capture_session_v1_create_frame(s);
  if (!frame || !buffer)
    exit(3);
  ext_image_copy_capture_frame_v1_add_listener(frame, &frames, NULL);
  ext_image_copy_capture_frame_v1_attach_buffer(frame, buffer);
  ext_image_copy_capture_frame_v1_damage_buffer(frame, 0, 0, width, height);
  ext_image_copy_capture_frame_v1_capture(frame);
}
static void stopped(void *d, Session *s) { exit(3); }
static const struct ext_image_copy_capture_session_v1_listener sessions = {
    size, format, device, dma, done, stopped};
static void closed(void *d, Handle *h) {
  if (h == window)
    exit(3);
  ext_foreign_toplevel_handle_v1_destroy(h);
}
static void skip(void *d, Handle *h) {}
static void skip_text(void *d, Handle *h, const char *str) {}
static void identifier(void *d, Handle *h, const char *id) {
  if (!strcmp(wanted, id))
    window = h;
}
static const struct ext_foreign_toplevel_handle_v1_listener handles = {
    closed, skip, skip_text, skip_text, identifier};
static void toplevel(void *d, List *l, Handle *h) {
  ext_foreign_toplevel_handle_v1_add_listener(h, &handles, NULL);
}
static void finished(void *d, List *l) {}
static const struct ext_foreign_toplevel_list_v1_listener list = {toplevel,
                                                                  finished};
static void add(void *d, struct wl_registry *reg, uint32_t id, const char *name,
                uint32_t v) {
#define BIND(x) wl_registry_bind(reg, id, &x##_interface, 1)
  if (!strcmp(name, "wl_shm"))
    shm = BIND(wl_shm);
  if (!strcmp(name, "ext_foreign_toplevel_list_v1")) {
    List *l = BIND(ext_foreign_toplevel_list_v1);
    ext_foreign_toplevel_list_v1_add_listener(l, &list, NULL);
  }
  if (!strcmp(name, "ext_image_copy_capture_manager_v1"))
    manager = BIND(ext_image_copy_capture_manager_v1);
  if (!strcmp(name, "ext_foreign_toplevel_image_capture_source_manager_v1"))
    sources = BIND(ext_foreign_toplevel_image_capture_source_manager_v1);
#undef BIND
}
static void del(void *d, struct wl_registry *r, uint32_t i) {}
int main(int argc, char **argv) {
  // ext_foreign_toplevel_handle_v1 identifiers are opaque printable ASCII.
  if (argc != 2 || !*argv[1] || strlen(argv[1]) > 32)
    return 2;
  for (const unsigned char *p = (const unsigned char *)argv[1]; *p; ++p)
    if (*p < 0x20 || *p > 0x7e)
      return 2;
  wanted = argv[1];
  alarm(2);
  struct wl_display *d = wl_display_connect(NULL);
  if (!d)
    return 4;
  struct wl_registry *r = wl_display_get_registry(d);
  const struct wl_registry_listener listener = {add, del};
  wl_registry_add_listener(r, &listener, NULL);
  if (wl_display_roundtrip(d) < 0 || !manager || !sources || !shm ||
      wl_display_roundtrip(d) < 0 || !window)
    return 3;
  struct ext_image_capture_source_v1 *src =
      ext_foreign_toplevel_image_capture_source_manager_v1_create_source(
          sources, window);
  if (!src)
    return 3;
  Session *session =
      ext_image_copy_capture_manager_v1_create_session(manager, src, 0);
  if (!session)
    return 3;
  ext_image_copy_capture_session_v1_add_listener(session, &sessions, NULL);
  ext_image_capture_source_v1_destroy(src);
  while (!complete && wl_display_dispatch(d) >= 0) {
  }
  wl_display_disconnect(d);
  if (!complete)
    return 3;
  int rc = encode();
  munmap(pixels, width * height * 4);
  return rc;
}
