// Test-only keyboard, bound to the PID, runtime and display of the
// isolated compositor spawned by the test.
#define _GNU_SOURCE
#include "virtual-keyboard.h"
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *manager;
static void add(void *d, struct wl_registry *r, uint32_t id, const char *n,
                uint32_t v) {
  if (!strcmp(n, "wl_seat"))
    seat = wl_registry_bind(r, id, &wl_seat_interface, 1);
  if (!strcmp(n, "zwp_virtual_keyboard_manager_v1"))
    manager =
        wl_registry_bind(r, id, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void del(void *d, struct wl_registry *r, uint32_t id) {}
int main(void) {
  alarm(35);
  if (!getenv("XDG_RUNTIME_DIR") ||
      strcmp(getenv("XDG_RUNTIME_DIR"), TEST_RUNTIME) ||
      getenv("WAYLAND_SOCKET") || !getenv("WAYLAND_DISPLAY") ||
      strcmp(getenv("WAYLAND_DISPLAY"), TEST_DISPLAY))
    return 7;
  struct wl_display *d = wl_display_connect(NULL);
  if (!d)
    return 2;
  struct ucred peer = {0};
  socklen_t len = sizeof(peer);
  if (getsockopt(wl_display_get_fd(d), SOL_SOCKET, SO_PEERCRED, &peer, &len) ||
      peer.pid != TEST_PID || peer.uid != getuid())
    return 7;
  struct wl_registry *r = wl_display_get_registry(d);
  struct wl_registry_listener l = {add, del};
  wl_registry_add_listener(r, &l, NULL);
  wl_display_roundtrip(d);
  if (!manager || !seat)
    return 3;
  struct zwp_virtual_keyboard_v1 *keyboard =
      zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(manager, seat);
  struct xkb_context *ctx = xkb_context_new(0);
  struct xkb_keymap *map = xkb_keymap_new_from_names(ctx, NULL, 0);
  char *text = xkb_keymap_get_as_string(map, XKB_KEYMAP_FORMAT_TEXT_V1);
  size_t size = strlen(text) + 1;
  int fd = memfd_create("test-keymap", MFD_CLOEXEC);
  if (write(fd, text, size) != (ssize_t)size)
    return 4;
  lseek(fd, 0, SEEK_SET);
  zwp_virtual_keyboard_v1_keymap(keyboard, 1, fd, size);
  close(fd);
  free(text);
  xkb_keymap_unref(map);
  xkb_context_unref(ctx);
  wl_display_roundtrip(d);
  int c;
  while ((c = getchar()) != EOF) {
    int key;
    switch (c) {
    case 'a':
    case 'A':
      key = KEY_LEFTALT;
      break;
    case 't':
    case 'T':
      key = KEY_TAB;
      break;
    case 's':
    case 'S':
      key = KEY_LEFTSHIFT;
      break;
    case 'e':
    case 'E':
      key = KEY_ESC;
      break;
    case '\n':
      continue;
    default:
      return 5;
    }
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    zwp_virtual_keyboard_v1_key(
        keyboard, (uint32_t)(ts.tv_sec * 1000 + ts.tv_nsec / 1000000), key,
        c >= 'a');
    if (wl_display_flush(d) < 0)
      return 6;
  }
  wl_display_roundtrip(d);
  zwp_virtual_keyboard_v1_destroy(keyboard);
  wl_display_disconnect(d);
  return 0;
}
