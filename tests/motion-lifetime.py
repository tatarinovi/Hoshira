"""A stalled compositor must not keep a detached Hoshira cursor helper alive."""
import socket
import subprocess
import sys


def check(binary, *args):
    # A private socket stands in for Wayland. Don't send the first roundtrip
    # reply. No real display, cursor capture, movement or timers are needed.
    server, client = socket.socketpair()
    with server, client:
        server.settimeout(3)
        with subprocess.Popen(
            [sys.executable, "-I", "-c", """
import os, subprocess, sys
fd = int(sys.argv[1])
subprocess.Popen(sys.argv[2:], pass_fds=(fd,), env={"WAYLAND_SOCKET": str(fd)},
                 stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
os.close(fd)
sys.stdin.buffer.read(1)
""", str(client.fileno()), binary, *args],
            stdin=subprocess.PIPE,
            pass_fds=(client.fileno(),),
        ) as owner:
            client.close()
            try:
                assert server.recv(4096), "no Wayland request"
                owner.stdin.close()
                assert owner.wait(timeout=3) == 0
                try:
                    while server.recv(4096):
                        pass
                except TimeoutError as error:
                    raise AssertionError("motion helper outlived its UI") from error
            finally:
                server.close()
                owner.stdin.close()


if __name__ == "__main__":
    check(sys.argv[1])
    check(sys.argv[1], "--position", "TEST")
    print("MOTION_LIFETIME_PASS")
