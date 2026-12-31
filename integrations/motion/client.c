#define _GNU_SOURCE
#include "ext-image-capture-source.h"
#include "ext-image-copy-capture.h"
#include <png.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <unistd.h>
#include <wayland-client.h>

typedef struct ext_image_copy_capture_cursor_session_v1 Cursor;
typedef struct ext_image_copy_capture_session_v1 Session;
typedef struct ext_image_copy_capture_frame_v1 Frame;
extern bool motion(uint32_t, int, int, bool);
extern void sprite(uint32_t, int, int, const void *, size_t);
static struct wl_shm *shm;
static struct wl_pointer *pointer;
static struct ext_output_image_capture_source_manager_v1 *sources;
static struct ext_image_copy_capture_manager_v1 *manager;
// Non-null in position-only mode. Never request a capture session in this mode.
static const char *target;
typedef struct Output {
  struct Output *next;
  uint32_t id, w, h;
  int hx, hy;
  struct wl_output *out;
  Cursor *cursor;
  Session *session;
  Frame *frame;
  struct wl_buffer *buffer;
  void *mem;
  size_t size;
  bool argb;
  bool selected;
} Output;
static Output *outputs;
static void release(Output *o) {
  if (o->frame)
    ext_image_copy_capture_frame_v1_destroy(o->frame);
  if (o->buffer)
    wl_buffer_destroy(o->buffer);
  if (o->mem)
    munmap(o->mem, o->size);
  o->frame = NULL;
  o->buffer = NULL;
  o->mem = NULL;
}
static void request(Output *o);
static void ready(void *data, Frame *f) {
  Output *o = data;
  png_image img = {.version = PNG_IMAGE_VERSION,
                   .width = o->w,
                   .height = o->h,
                   .format = PNG_FORMAT_BGRA};
  // wl_shm ARGB is premultiplied, PNG expects straight alpha.
  unsigned char *p = o->mem;
  for (size_t i = 0; i < o->size; i += 4)
    if (p[i + 3])
      for (int c = 0; c < 3; c++)
        p[i + c] = (unsigned)p[i + c] * 255 / p[i + 3];
  size_t n = PNG_IMAGE_PNG_SIZE_MAX(img);
  void *png = malloc(n);
  if (png && png_image_write_to_memory(&img, png, &n, 0, p, 0, NULL))
    sprite(o->id, o->hx, o->hy, png, n);
  free(png);
  png_image_free(&img);
  ext_image_copy_capture_frame_v1_destroy(f);
  o->frame = NULL;
}
static void failed(void *d, Frame *f, uint32_t reason) {
  Output *o = d;
  ext_image_copy_capture_frame_v1_destroy(f);
  o->frame = NULL;
  motion(o->id, 0, 0, true);
}
static void transform(void *d, Frame *f, uint32_t t) {}
static void damage(void *d, Frame *f, int x, int y, int w, int h) {}
static void presentation(void *d, Frame *f, uint32_t a, uint32_t b,
                         uint32_t c) {}
static const struct ext_image_copy_capture_frame_v1_listener frames = {
    transform, damage, presentation, ready, failed};
static void request(Output *o) {
  o->frame = ext_image_copy_capture_session_v1_create_frame(o->session);
  ext_image_copy_capture_frame_v1_add_listener(o->frame, &frames, o);
  ext_image_copy_capture_frame_v1_attach_buffer(o->frame, o->buffer);
  ext_image_copy_capture_frame_v1_damage_buffer(o->frame, 0, 0, o->w, o->h);
  ext_image_copy_capture_frame_v1_capture(o->frame);
}
static void size(void *d, Session *s, uint32_t w, uint32_t h) {
  Output *o = d;
  o->w = w;
  o->h = h;
}
static void format(void *d, Session *s, uint32_t v) {
  if (v == WL_SHM_FORMAT_ARGB8888)
    ((Output *)d)->argb = true;
}
static void device(void *d, Session *s, struct wl_array *a) {}
static void dma(void *d, Session *s, uint32_t v, struct wl_array *a) {}
static void done(void *d, Session *s) {
  Output *o = d;
  release(o);
  if (!o->argb || !o->w || !o->h || o->w > 512 || o->h > 512)
    return;
  o->size = o->w * o->h * 4;
  int fd = memfd_create("hoshira-cursor", MFD_CLOEXEC);
  if (fd < 0)
    return;
  if (ftruncate(fd, o->size)) {
    close(fd);
    return;
  }
  o->mem = mmap(NULL, o->size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  if (o->mem == MAP_FAILED) {
    o->mem = NULL;
    close(fd);
    return;
  }
  struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, o->size);
  close(fd);
  o->buffer = wl_shm_pool_create_buffer(pool, 0, o->w, o->h, o->w * 4,
                                        WL_SHM_FORMAT_ARGB8888);
  wl_shm_pool_destroy(pool);
}
static void stopped(void *d, Session *s) { release(d); }
static const struct ext_image_copy_capture_session_v1_listener sessions = {
    size, format, device, dma, done, stopped};
static void reset(void *d, Cursor *c) {
  if (target) {
    puts("leave");
    fflush(stdout);
    return;
  }
  motion(((Output *)d)->id, 0, 0, true);
}
static void position(void *d, Cursor *c, int x, int y) {
  if (target) {
    printf("%d %d\n", x, y);
    fflush(stdout);
    return;
  }
  Output *o = d;
  if (motion(o->id, x, y, false) && o->buffer && !o->frame)
    request(o);
}
static void hotspot(void *d, Cursor *c, int x, int y) {
  Output *o = d;
  o->hx = x;
  o->hy = y;
}
static const struct ext_image_copy_capture_cursor_session_v1_listener cursors =
    {reset, reset, position, hotspot};
static void geometry(void *d, struct wl_output *o, int a, int b, int c, int e,
                     int f, const char *g, const char *h, int i) {}
static void mode(void *d, struct wl_output *o, uint32_t f, int w, int h,
                 int hz) {}
static void scale(void *d, struct wl_output *o, int s) {}
static void description(void *d, struct wl_output *o, const char *s) {}
static void name(void *d, struct wl_output *out, const char *s) {
  if (target) {
    ((Output *)d)->selected = !strcmp(target, s);
    return;
  }
  printf("output %u %s\n", ((Output *)d)->id, s);
  fflush(stdout);
}
static void complete(void *d, struct wl_output *out) {
  Output *o = d;
  if (o->cursor || !pointer || !manager || !sources || (target ? !o->selected : !shm))
    return;
  struct ext_image_capture_source_v1 *src =
      ext_output_image_capture_source_manager_v1_create_source(sources, out);
  o->cursor = ext_image_copy_capture_manager_v1_create_pointer_cursor_session(
      manager, src, pointer);
  ext_image_capture_source_v1_destroy(src);
  ext_image_copy_capture_cursor_session_v1_add_listener(o->cursor, &cursors, o);
  if (target)
    return;
  // Only the cursor object's session can be requested here. No output frames.
  o->session =
      ext_image_copy_capture_cursor_session_v1_get_capture_session(o->cursor);
  ext_image_copy_capture_session_v1_add_listener(o->session, &sessions, o);
}
static const struct wl_output_listener output_events = {
    geometry, mode, complete, scale, name, description};
static void global(void *d, struct wl_registry *r, uint32_t id,
                   const char *iface, uint32_t v) {
#define BIND(type, ver) wl_registry_bind(r, id, &type##_interface, ver)
  if (!strcmp(iface, "wl_shm"))
    shm = BIND(wl_shm, 1);
  if (!strcmp(iface, "wl_seat") && !pointer)
    pointer = wl_seat_get_pointer(BIND(wl_seat, 1));
  if (!strcmp(iface, "ext_output_image_capture_source_manager_v1"))
    sources = BIND(ext_output_image_capture_source_manager_v1, 1);
  if (!strcmp(iface, "ext_image_copy_capture_manager_v1"))
    manager = BIND(ext_image_copy_capture_manager_v1, 1);
  if (!strcmp(iface, "wl_output") && v >= 4) {
    Output *o = calloc(1, sizeof *o);
    if (!o)
      exit(1);
    o->id = id;
    o->next = outputs;
    outputs = o;
    o->out = BIND(wl_output, 4);
    wl_output_add_listener(o->out, &output_events, o);
  }
}
static void removed(void *d, struct wl_registry *r, uint32_t id) {
  for (Output **it = &outputs; *it; it = &(*it)->next) {
    Output *o = *it;
    if (o->id != id)
      continue;
    *it = o->next;
    release(o);
    if (o->session)
      ext_image_copy_capture_session_v1_destroy(o->session);
    if (o->cursor)
      ext_image_copy_capture_cursor_session_v1_destroy(o->cursor);
    if (!target || o->selected)
      reset(o, NULL);
    wl_output_release(o->out);
    free(o);
    return;
  }
}
static const struct wl_registry_listener registry_events = {global, removed};
int watch(const char *output) {
  // The UI owns the subscription. Even a blocked display roundtrip must end
  // if the UI crashes. Recheck the parent across the prctl race.
  pid_t owner = getppid();
  if (prctl(PR_SET_PDEATHSIG, SIGTERM) < 0 || getppid() != owner)
    return 1;
  target = output;
  struct wl_display *display = wl_display_connect(NULL);
  if (!display)
    return 1;
  struct wl_registry *r = wl_display_get_registry(display);
  wl_registry_add_listener(r, &registry_events, NULL);
  if (wl_display_roundtrip(display) < 0 || !pointer || !sources || !manager ||
      (!target && !shm))
    return 2;
  while (wl_display_dispatch(display) >= 0) {
  }
  return 0;
}
