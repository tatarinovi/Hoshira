.pragma library

// Russian five-day work week. Annual transfers are separate from fixed dates.
const holidays = [101,102,103,104,105,106,107,108,223,308,501,509,612,1104];
const transfers = {
    2026: [109,309,511,1231],
    2027: [222,503,510,614,1105,1231]
};

function isDayOff(date) {
    const year = date.getFullYear();
    const key = (date.getMonth()+1)*100 + date.getDate();
    if (year === 2027 && key === 220) return false;
    return date.getDay() === 0 || date.getDay() === 6 ||
        holidays.includes(key) || (transfers[year] ?? []).includes(key);
}

function monthName(locale, date) {
    const name = locale.standaloneMonthName(date.getMonth());
    return name.charAt(0).toUpperCase() + name.slice(1);
}

function meetingAt(periods, now, minutes = 10) {
    if (!minutes) return null;
    let upcoming = null;
    let current = null;
    for (const period of periods) {
        if (period.event.allDay || !(period.until > now && period.from <= now + minutes * 60000))
            continue;
        if (period.from > now) {
            if (!upcoming || period.from < upcoming.from)
                upcoming = period;
        } else if (!current || period.from > current.from) {
            current = period;
        }
    }
    return upcoming ?? current;
}

function canJoin(link) {
    return /^https?:\/\/[^/?#@\\\s]+(?:[/?#][^\s\\]*)?$/i.test(link ?? "");
}

// All-day CalDAV events use local dates and an exclusive end. Keep civil
// day boundaries even across a daylight-saving transition.
function timestamp(event, key) {
    return new Date(event.allDay ? event[key] + "T00:00:00" : event[key]).getTime();
}

function periods(events) {
    return events.map(event => ({event, from: timestamp(event, "start"), until: timestamp(event, "end")}));
}

function eventsOn(rows, date) {
    const start = new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
    const end = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1).getTime();
    return rows.filter(p => p.from < end && (p.until > start || (p.from === p.until && p.from >= start))).map(p => p.event);
}

function isPast(event, now) {
    return timestamp(event, "end") <= now.getTime();
}

function isCurrent(event, now) {
    return !event.allDay && timestamp(event, "start") <= now.getTime() && now.getTime() < timestamp(event, "end");
}
