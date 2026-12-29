"""In-memory DAV responses. Injected only into a private copy of caldav_worker.py."""
def request(url, user, password, method, body):
    if user != 'demo' or password != 'fixture-password':
        raise ValueError('invalid test credentials')
    base = 'https://calendar.invalid/'
    assert url.startswith(base)
    assert ET.fromstring(body).tag == (D + 'propfind' if method == 'PROPFIND' else C + 'calendar-query')
    if url == base:
        item = '<d:current-user-principal><d:href>/people/demo/</d:href></d:current-user-principal>'
    elif url == base + 'people/demo/':
        item = '<c:calendar-home-set><d:href>/home/</d:href></c:calendar-home-set>'
    elif url == base + 'home/':
        item = '<d:href>work/</d:href><d:resourcetype><c:calendar/></d:resourcetype>'
    else:
        assert url == base + 'home/work/' and method == 'REPORT'
        today = dt.date.today()
        stamp = lambda offset: (today + dt.timedelta(days=offset)).strftime('%Y%m%d')
        item = f'''<c:calendar-data>BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Hoshira//Test//RU
BEGIN:VEVENT
UID:all-day
DTSTART;VALUE=DATE:{stamp(0)}
DTEND;VALUE=DATE:{stamp(2)}
SUMMARY:Два дня
END:VEVENT
BEGIN:VEVENT
UID:repeat
DTSTART:{stamp(0)}T110000
DURATION:PT1H
RRULE:FREQ=DAILY;COUNT=3
EXDATE:{stamp(1)}T110000
SUMMARY:Встреча
DESCRIPTION:https://telemost.360.yandex.ru/j/1234
END:VEVENT
BEGIN:VEVENT
UID:cancelled
STATUS:CANCELLED
DTSTART:{stamp(0)}T130000
DTEND:{stamp(0)}T140000
SUMMARY:Отменено
END:VEVENT
END:VCALENDAR
</c:calendar-data>'''
    return ET.fromstring(f'<d:multistatus xmlns:d="DAV:" xmlns:c="urn:ietf:params:xml:ns:caldav"><d:response>{item}</d:response></d:multistatus>')
