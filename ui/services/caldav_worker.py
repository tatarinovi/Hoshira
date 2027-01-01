# SPDX-License-Identifier: GPL-3.0-only
# Adapted from Nayori for Hoshira. See LICENSES/Nayori.md.
"""Read-only CalDAV bridge. Credentials travel over stdin and Secret Service only."""
import base64
import datetime as dt
import hashlib
import html
import json
from pathlib import Path
import re
import resource
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

# Under -I only import siblings from this installation, never the working directory.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from service_text import TEXT

D = '{DAV:}'
C = '{urn:ietf:params:xml:ns:caldav}'
LIMIT = 8 * 1024 * 1024


class CalendarError(ValueError):
    """Only these messages are safe to show in the UI."""


def validate(url, user):
    try:
        parsed = urllib.parse.urlsplit(url)
        port = parsed.port
    except ValueError:
        raise CalendarError(TEXT["calendar.invalid_url"]) from None
    if (not url.startswith('https://') or not parsed.hostname or port == 0
            or len(url.encode()) > 2048 or '@' in parsed.netloc
            or any(c in '?#\\' or c.isspace() or not c.isprintable() for c in url)):
        raise CalendarError(TEXT["calendar.https_required"])
    if (not user or user.strip() != user or ':' in user or not user.isprintable()
            or len(user.encode()) > 320):
        raise CalendarError(TEXT["calendar.invalid_login"])


def identity(url, user):
    return hashlib.sha256((url + '\n' + user).encode()).hexdigest()


def activate_secret_service():
    """On Plasma, KWallet may only advertise the KDE activation alias."""
    command = ['busctl', '--user', '--no-pager']
    try:
        reply = subprocess.run(command + ['list'], capture_output=True, text=True, timeout=5, check=True)
        names = {line.split()[0] for line in reply.stdout.splitlines() if line.strip()}
        if 'org.freedesktop.secrets' not in names and 'org.kde.secretservicecompat' in names:
            subprocess.run(command + [
                'call', 'org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus',
                'StartServiceByName', 'su', 'org.kde.secretservicecompat', '0',
            ], capture_output=True, timeout=10, check=True)
    except (OSError, subprocess.SubprocessError):
        # secret-tool can still activate a standard provider on its own.
        pass


def secret(key, password=None):
    activate_secret_service()
    args = ['secret-tool', 'lookup' if password is None else 'store', 'application', 'hoshira-calendar', 'account', key]
    if password is not None:
        args[2:2] = ['--label=Hoshira CalDAV']
    try:
        result = subprocess.run(args, input=password, text=True, capture_output=True, timeout=30, check=False)
        # A silent lookup miss can mean the account predates the rename.
        # Never retry a store, an explicit error or a failed DAV login.
        if password is None and result.returncode == 1 and not result.stderr.strip() and not result.stdout:
            legacy = ['secret-tool', 'lookup', 'application', 'sorae-calendar', 'account', key]
            result = subprocess.run(legacy, text=True, capture_output=True, timeout=30, check=False)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise CalendarError(TEXT["calendar.store_unavailable"]) from exc
    if result.returncode or (password is None and not result.stdout.rstrip('\n')):
        raise CalendarError(TEXT["calendar.store_locked"])
    return result.stdout.rstrip('\n') if password is None else password


def request(url, user, password, method, body):
    validate(url, user)
    # Never send credentials across redirects (including to another origin).
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            return None
    req = urllib.request.Request(url, body.encode(), method=method, headers={
        'Authorization': 'Basic ' + base64.b64encode((user + ':' + password).encode()).decode(),
        'Content-Type': 'application/xml; charset=utf-8', 'Depth': '1'})
    with urllib.request.build_opener(NoRedirect).open(req, timeout=15) as response:
        data = response.read(LIMIT + 1)
    if len(data) > LIMIT or b'\0' in data or b'<!DOCTYPE' in data.upper() or b'<!ENTITY' in data.upper():
        raise CalendarError(TEXT["calendar.invalid_response"])
    return ET.fromstring(data)


def same_origin(base, href):
    target = urllib.parse.urljoin(base, href)
    if urllib.parse.urlsplit(target)[:2] != urllib.parse.urlsplit(base)[:2]:
        raise CalendarError(TEXT["calendar.unexpected_origin"])
    return target


def calendars(url, user, password):
    body = '<d:propfind xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop><d:resourcetype/><d:current-user-principal/><c:calendar-home-set/></d:prop></d:propfind>'
    visited = set()
    queue = [url]
    found = []
    while queue and len(visited) < 4:
        current = queue.pop(0)
        if current in visited:
            continue
        visited.add(current)
        tree = request(current, user, password, 'PROPFIND', body)
        for response in tree.findall(D + 'response'):
            href = response.findtext(D + 'href')
            if href and response.find('.//' + C + 'calendar') is not None:
                found.append(same_origin(current, href))
            for tag in [D + 'current-user-principal', C + 'calendar-home-set']:
                for node in response.findall('.//' + tag + '/' + D + 'href'):
                    queue.append(same_origin(current, node.text or ''))
        if found:
            return sorted(set(found))[:20]
    raise CalendarError(TEXT["calendar.not_found"])


def event_link(description):
    """Prefer meeting links; otherwise use the first HTTP(S) URL in the description."""
    links = []
    for match in re.finditer(r"https?://[^\s<>\"']+", html.unescape(description), re.IGNORECASE):
        candidate = match.group().rstrip('.,;:!?)]}')
        try:
            parsed = urllib.parse.urlsplit(candidate)
            if parsed.hostname and '@' not in parsed.netloc and '\\' not in candidate and len(candidate) <= 4096:
                links.append(candidate)
        except ValueError:
            continue
    for link in links:
        if urllib.parse.urlsplit(link).hostname.lower() in ('telemost.360.yandex.ru', 'peregovorka.mos.ru'):
            return link
    return links[0] if links else ''


def events(url, user, password):
    try:
        import icalendar
        import recurring_ical_events
    except ImportError as exc:
        raise CalendarError(TEXT["calendar.missing_dependencies"]) from exc
    now = dt.datetime.now(dt.timezone.utc)
    start, end = now - dt.timedelta(days=31), now + dt.timedelta(days=366)
    body = '<c:calendar-query xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:prop><c:calendar-data/></d:prop><c:filter><c:comp-filter name="VCALENDAR"><c:comp-filter name="VEVENT"><c:time-range start="%s" end="%s"/></c:comp-filter></c:comp-filter></c:filter></c:calendar-query>' % (start.strftime('%Y%m%dT%H%M%SZ'), end.strftime('%Y%m%dT%H%M%SZ'))
    result = []
    for collection in calendars(url, user, password):
        tree = request(collection, user, password, 'REPORT', body)
        for node in tree.iter(C + 'calendar-data'):
            calendar = icalendar.Calendar.from_ical(node.text or '')
            for event in recurring_ical_events.of(calendar).between(start, end):
                if str(event.get('STATUS', '')) == 'CANCELLED':
                    continue
                begin = event.decoded('DTSTART')
                finish = event.decoded('DTEND', begin)
                all_day = not isinstance(begin, dt.datetime)
                def stamp(value):
                    if isinstance(value, dt.datetime):
                        return value.astimezone().isoformat()
                    return value.isoformat()
                result.append({'title': str(event.get('SUMMARY', TEXT["calendar.untitled"]))[:500], 'start': stamp(begin), 'end': stamp(finish), 'allDay': all_day, 'link': event_link(str(event.get('DESCRIPTION', '')))})
                if len(result) > 5000:
                    raise CalendarError(TEXT["calendar.event_limit"])
    return sorted(result, key=lambda event: event['start'])


def handle(message):
    url, user = message.get('url', ''), message.get('user', '')
    if not url and not user:
        return {'events': [], 'error': ''}
    validate(url, user)
    key = identity(url, user)
    password = message.get('password') or secret(key)
    result = events(url, user, password)
    if message.get('password'):
        secret(key, password)
    return {'events': result, 'error': '', 'connected': True}


def process(line):
    try:
        return handle(json.loads(line))
    except CalendarError as exc:
        return {'error': str(exc)}
    except urllib.error.HTTPError as exc:
        if exc.code in (401, 403):
            return {'error': TEXT["calendar.access_denied"]}
        if 300 <= exc.code < 400:
            return {'error': TEXT["calendar.redirect"]}
        return {'error': TEXT["calendar.http_error"].format(status=exc.code)}
    except (ValueError, ET.ParseError):
        return {'error': TEXT["calendar.invalid_data"]}
    except MemoryError:
        return {'error': TEXT["calendar.too_large"]}
    except Exception:
        return {'error': TEXT["calendar.unavailable"]}


if __name__ == '__main__':
    # Bound recurrence expansion before the library materializes occurrences.
    ceiling = 512 * 1024 * 1024
    soft, hard = resource.getrlimit(resource.RLIMIT_AS)
    if soft == resource.RLIM_INFINITY or soft > ceiling:
        resource.setrlimit(resource.RLIMIT_AS, (ceiling, hard))
    print(json.dumps(process(sys.stdin.readline()), ensure_ascii=False))
