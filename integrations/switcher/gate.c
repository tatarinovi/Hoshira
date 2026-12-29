#define _GNU_SOURCE
#include "layer.h"
#include <poll.h>
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <xkbcommon/xkbcommon.h>
const struct wl_interface xdg_popup_interface = {0};
static struct wl_shm *shm;
static struct wl_compositor *compositor;
static struct zwlr_layer_shell_v1 *shell;
static struct wl_surface *surface;
static struct wl_seat *seat;
static struct wl_buffer *buffer;
static uint32_t altmask;
static int entered, shown, done, commit;
static long now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1000 + t.tv_nsec / 1000000;
}
static void keymap(void *d, struct wl_keyboard *k, uint32_t fmt, int fd,
                   uint32_t size) {
  struct xkb_context *ctx = xkb_context_new(0);
  if (!ctx || size < 2 || size > 16777216)
    exit(5);
  if (fmt != WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1)
    exit(5);
  char *p = mmap(NULL, size, PROT_READ, MAP_PRIVATE, fd, 0);
  if (p == MAP_FAILED)
    exit(2);
  struct xkb_keymap *map = xkb_keymap_new_from_buffer(
      ctx, p, size - 1, XKB_KEYMAP_FORMAT_TEXT_V1, 0);
  if (!map)
    exit(6);
  xkb_mod_index_t ix = xkb_keymap_mod_get_index(map, XKB_MOD_NAME_ALT);
  if (ix >= 32)
    exit(8);
  altmask = 1u << ix;
  munmap(p, size);
  close(fd);
  xkb_keymap_unref(map);
  xkb_context_unref(ctx);
}
static void enter(void *d, struct wl_keyboard *k, uint32_t serial,
                  struct wl_surface *s, struct wl_array *keys) {
  entered = 1;
}
static void leave(void *d, struct wl_keyboard *k, uint32_t serial,
                  struct wl_surface *s) {
  done = 1;
}
static void key(void *d, struct wl_keyboard *k, uint32_t serial, uint32_t t,
                uint32_t key, uint32_t state) {
  if (key == KEY_ESC && state == WL_KEYBOARD_KEY_STATE_PRESSED) {
    done = 1;
    commit = 0;
  }
}
static void modifiers(void *d, struct wl_keyboard *k, uint32_t serial,
                      uint32_t depressed, uint32_t latched, uint32_t locked,
                      uint32_t group) {
  if (done || !entered || !altmask)
    return;
  if (!(altmask & depressed)) {
    done = 1;
    commit = 1;
  } else
    entered = 2;
}
static const struct wl_keyboard_listener keyboard = {keymap, enter, leave, key,
                                                     modifiers};
static void configure(void *d, struct zwlr_layer_surface_v1 *l, uint32_t serial,
                      uint32_t w, uint32_t h) {
  zwlr_layer_surface_v1_ack_configure(l, serial);
  wl_surface_attach(surface, buffer, 0, 0);
  wl_surface_damage(surface, 0, 0, 1, 1);
  wl_surface_commit(surface);
}
static void closed(void *d, struct zwlr_layer_surface_v1 *l) { done = 1; }
static const struct zwlr_layer_surface_v1_listener config = {configure, closed};
static void add(void *d, struct wl_registry *r, uint32_t id, const char *n,
                uint32_t version) {
#define BIND(x) wl_registry_bind(r, id, &x##_interface, 1)
  if (!strcmp(n, "wl_seat"))
    seat = BIND(wl_seat);
  if (!strcmp(n, "wl_shm"))
    shm = BIND(wl_shm);
  if (!strcmp(n, "wl_compositor"))
    compositor = BIND(wl_compositor);
  if (!strcmp(n, "zwlr_layer_shell_v1"))
    shell = BIND(zwlr_layer_shell_v1);
}
static void del(void *d, struct wl_registry *r, uint32_t id) {}
int main(void) {
  alarm(32);
  setvbuf(stdout, NULL, _IONBF, 0);
  struct wl_display *d = wl_display_connect(NULL);
  if (!d)
    return 2;
  struct wl_registry *r = wl_display_get_registry(d);
  struct wl_registry_listener listener = {add, del};
  wl_registry_add_listener(r, &listener, NULL);
  wl_display_roundtrip(d);
  if (!seat || !shm || !compositor || !shell)
    return 3;
  struct wl_keyboard *k = wl_seat_get_keyboard(seat);
  wl_keyboard_add_listener(k, &keyboard, NULL);
  int fd = memfd_create("alt-gate", MFD_CLOEXEC);
  if (fd < 0 || ftruncate(fd, 4))
    return 4;
  struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, 4);
  close(fd);
  buffer = wl_shm_pool_create_buffer(pool, 0, 1, 1, 4, WL_SHM_FORMAT_ARGB8888);
  surface = wl_compositor_create_surface(compositor);
  struct wl_region *region = wl_compositor_create_region(compositor);
  wl_surface_set_input_region(surface, region);
  struct zwlr_layer_surface_v1 *layer = zwlr_layer_shell_v1_get_layer_surface(
      shell, surface, NULL, ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY,
      "hoshira-alt-gate");
  zwlr_layer_surface_v1_set_size(layer, 1, 1);
  zwlr_layer_surface_v1_set_keyboard_interactivity(
      layer, ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_EXCLUSIVE);
  zwlr_layer_surface_v1_add_listener(layer, &config, NULL);
  wl_surface_commit(surface);
  long start = now();
  while (!done && now() - start < 30000) {
    wl_display_flush(d);
    struct pollfd p = {.fd = wl_display_get_fd(d), .events = POLLIN};
    int rc = poll(&p, 1, shown ? 250 : 10);
    if (rc < 0 || (rc > 0 && wl_display_dispatch(d) < 0))
      break;
    if (!done && !shown && now() - start >= 140 && entered == 2) {
      shown = 1;
      puts("SHOW");
    }
  }

  wl_display_disconnect(d);
  return commit ? 0 : (entered ? 1 : 3);
}
