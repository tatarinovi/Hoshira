pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQml
import Quickshell

// One request chain per UI. No automatic location discovery or disk storage.
Scope {
    id: service
    required property string city
    property var location: null
    property var forecast: null
    property var request: null
    property string issue: ""
    readonly property bool loading: !!request
    readonly property string place: location?.name ?? city
    readonly property var temperature: forecast?.temperature ?? null
    readonly property string summary: forecast?.summary ?? ""
    readonly property var days: forecast?.days ?? []
    readonly property var hours: forecast?.hours ?? []
    readonly property string phase: forecast?.phase ?? "day"
    readonly property int code: forecast?.code ?? 0
    readonly property string updated: forecast?.updated ?? ""

    onCityChanged: {
        cancel();
        location = null;
        forecast = null;
        issue = "";
        refreshTimer.stop();
        delay.stop();
        if (city.trim()) delay.restart();
    }
    Component.onCompleted: if (city.trim()) delay.restart()
    Component.onDestruction: cancel()

    Timer {
        id: delay
        interval: 600
        onTriggered: service.refresh()
    }
    Timer {
        id: refreshTimer
        onTriggered: service.refresh()
    }
    Timer {
        id: timeout
        interval: 12000
        onTriggered: {
            service.cancel();
            service.fail(Tr.t("weatherService.server"));
        }
    }
    function cancel(): void {
        timeout.stop();
        const active = request;
        request = null;
        if (active) active.abort();
    }
    function fail(message: string): void {
        issue = message;
        refreshTimer.interval = 10 * 60 * 1000;
        refreshTimer.restart();
    }
    function conditions(code: int): string {
        if (code === 0) return Tr.t("weatherService.clear");
        if (code === 1) return Tr.t("weatherService.mostlyClear");
        if (code === 2) return Tr.t("weatherService.partlyCloudy");
        if (code === 3) return Tr.t("weatherService.overcast");
        if (code === 45 || code === 48) return Tr.t("weatherService.fog");
        if (code >= 51 && code <= 57) return Tr.t("weatherService.drizzle");
        if (code === 66 || code === 67) return Tr.t("weatherService.freezingRain");
        if (code >= 61 && code <= 65) return Tr.t("weatherService.rain");
        if (code >= 71 && code <= 77 || code === 85 || code === 86) return Tr.t("weatherService.snow");
        if (code >= 80 && code <= 82) return Tr.t("weatherService.shower");
        if (code >= 95 && code <= 99) return Tr.t("weatherService.storm");
        return Tr.t("weatherService.noDescription");
    }
    function refresh(): void {
        if (!city.trim() || loading) return;
        delay.stop();
        refreshTimer.stop();
        issue = "";
        if (!location) {
            fetchJson("https://geocoding-api.open-meteo.com/v1/search?count=1&language=" + Tr.language + "&name=" + encodeURIComponent(city.trim()), true);
        } else {
            fetchJson("https://api.open-meteo.com/v1/forecast?latitude=" + location.latitude + "&longitude=" + location.longitude
                + "&current=temperature_2m,weather_code,is_day,wind_speed_10m,wind_direction_10m,relative_humidity_2m"
                + "&hourly=temperature_2m,weather_code,precipitation,is_day"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&wind_speed_unit=ms&timezone=auto&forecast_days=7", false);
        }
    }
    function fetchJson(url: string, lookup: bool): void {
        const xhr = new XMLHttpRequest();
        request = xhr;
        xhr.onreadystatechange = function() {
            if (xhr !== service.request || xhr.readyState !== XMLHttpRequest.DONE) return;
            timeout.stop();
            service.request = null;
            if (xhr.status !== 200) {
                service.fail(Tr.t("weatherService.weatherTemporaryUnavailable"));
                return;
            }
            try {
                const data = JSON.parse(xhr.responseText);
                if (lookup) service.receiveLocation(data);
                else service.receiveForecast(data);
            } catch (e) {
                service.fail(Tr.t("weatherService.failedRead"));
            }
        };
        xhr.open("GET", url);
        timeout.restart();
        xhr.send();
    }
    function receiveLocation(data: var): void {
        const result = data.results?.[0];
        if (!result) {
            issue = Tr.t("weatherService.cityCheckNameSettings");
            return;
        }
        if (!Number.isFinite(result.latitude) || !Number.isFinite(result.longitude) || typeof result.name !== "string")
            throw new Error("location");
        location = {name:[result.name, result.country_code].filter(Boolean).join(", "),
                    latitude:result.latitude, longitude:result.longitude};
        refresh();
    }
    // All timestamps are local ISO strings for the selected city.
    function phaseAt(time: string, rise: string, set: string, daylight: bool): string {
        const minutes = stamp => Number(stamp.slice(11,13))*60 + Number(stamp.slice(14,16));
        const t = minutes(time);
        if (rise && Math.abs(t - minutes(rise)) <= 45) return "dawn";
        if (set && Math.abs(t - minutes(set)) <= 45) return "dusk";
        return daylight ? "day" : "night";
    }
    function nextHours(series: var, time: string): var {
        if (!time || !Array.isArray(series?.time)) return [];
        const rows = [];
        for (let i = 0; i < series.time.length && rows.length < 24; ++i) {
            const stamp = series.time[i];
            if (typeof stamp !== "string" || stamp <= time) continue;
            const temp = series.temperature_2m?.[i];
            const code = series.weather_code?.[i];
            const rain = series.precipitation?.[i];
            if (!Number.isFinite(temp) || !Number.isInteger(code)) continue;
            rows.push({time:stamp.slice(11,16), temperature:Math.round(temp), code:code,
                night:series.is_day?.[i] === 0, rain:Number.isFinite(rain) ? rain : null});
        }
        return rows;
    }
    function receiveForecast(data: var): void {
        const daily = data.daily;
        const now = data.current;
        if (!Number.isFinite(now.temperature_2m) || !Number.isInteger(now.weather_code) || !Array.isArray(daily.time)
            || daily.time.length < 1 || daily.time.length > 7) throw new Error("forecast");
        const rows = daily.time.map((date, i) => {
            const low = daily.temperature_2m_min[i];
            const high = daily.temperature_2m_max[i];
            if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || !Number.isFinite(low) || !Number.isFinite(high)
                || !Number.isInteger(daily.weather_code[i])) throw new Error("day");
            return {date:date, code:daily.weather_code[i], min:Math.round(low), max:Math.round(high), summary:service.conditions(daily.weather_code[i])};
        });
        const direction = Number.isFinite(now.wind_direction_10m)
            ? [Tr.t("common.from"),Tr.t("weatherService.northEast"),Tr.t("weatherService.east"),Tr.t("weatherService.southEast"),Tr.t("weatherService.south"),Tr.t("weatherService.southWest"),Tr.t("weatherService.west"),Tr.t("weatherService.northWest")][Math.round(now.wind_direction_10m / 45) % 8] : "";
        forecast = {code:now.weather_code, hours:nextHours(data.hourly, now.time ?? ""),
                    phase:phaseAt(now.time ?? "", daily.sunrise?.[0] ?? "", daily.sunset?.[0] ?? "", now.is_day !== 0),
                    humidity:Number.isFinite(now.relative_humidity_2m) ? now.relative_humidity_2m + " %" : "",
                    wind:Number.isFinite(now.wind_speed_10m) ? Math.round(now.wind_speed_10m) + Tr.t("weatherService.metersPerSecond") + direction : "",
                    temperature:Math.round(now.temperature_2m), summary:conditions(now.weather_code),
                    updated:Qt.formatDateTime(new Date(), "dd.MM HH:mm"), days:rows};
        issue = "";
        refreshTimer.interval = 30 * 60 * 1000;
        refreshTimer.restart();
    }
}
