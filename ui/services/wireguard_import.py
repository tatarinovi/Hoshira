"""One-shot WireGuard import. Only the resulting UUID crosses into QML."""
import os
import pwd
import resource
import stat
import sys

try:
    import gi
    gi.require_version("NM", "1.0")
    from gi.repository import GLib, NM
except (ImportError, ValueError):
    sys.exit(10)


def read_profile(path):
    info = os.stat(path)
    if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= 1024 * 1024:
        raise ValueError
    profile = NM.conn_wireguard_import(path)
    # Disable autoconnect BEFORE sending the new profile to NetworkManager.
    settings = profile.get_setting_connection()
    settings.props.autoconnect = False
    username = pwd.getpwuid(os.getuid()).pw_name
    if not settings.add_permission("user", username, None):
        raise ValueError
    tunnel = profile.get_setting(NM.SettingWireGuard)
    if not tunnel.props.private_key or not tunnel.get_peers_len() or not profile.verify():
        raise ValueError
    return profile


def save_profile(client, profile):
    for known in client.get_connections():
        if (known.get_id() == profile.get_id()
                or known.get_interface_name() == profile.get_interface_name()):
            return 12
    loop = GLib.MainLoop()
    saved = None

    def finish(source, result):
        nonlocal saved
        try:
            saved = source.add_connection_finish(result)
        except GLib.Error:
            pass
        finally:
            loop.quit()

    client.add_connection_async(profile, True, None, finish)
    loop.run()
    if not saved:
        return 13
    print(saved.get_uuid())
    return 0


def main():
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    if not hasattr(NM, "conn_wireguard_import"):
        return 10
    # libnm diagnostics can contain fragments of a configuration. Never echo them.
    try:
        profile = read_profile(sys.argv[1])
    except Exception:
        return 11
    try:
        return save_profile(NM.Client.new(None), profile)
    except Exception:
        return 13


if __name__ == "__main__":
    sys.exit(main())
