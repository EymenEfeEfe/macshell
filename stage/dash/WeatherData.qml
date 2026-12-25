import QtQuick

Item {
    id: root

    visible: false
    width: 0
    height: 0

    property bool live: false

    readonly property int staleMs: 20 * 60 * 1000
    readonly property int retryMs: 60 * 1000
    readonly property int requestTimeoutMs: 15000

    property bool loading: false
    property bool failed: false
    property bool hasData: false

    property double lastSuccessAt: 0
    property double lastErrorAt: 0

    property string city: ""
    property int currentTemp: 0
    property int apparentTemp: 0
    property int humidity: 0
    property int windSpeed: 0
    property bool isDay: true
    property int weatherCode: 0
    property string condition: ""
    property string icon: "cloud"
    property int todayHigh: 0
    property int todayLow: 0
    property var hourly: []
    property var daily: []

    property bool _hasLocation: false
    property real _lat: 0
    property real _lon: 0
    property int _reqSeq: 0
    property var _activeXhr: null

    function wmoCondition(code: int): string {
        switch (code) {
        case 0: return "Açık";
        case 1: return "Çoğunlukla açık";
        case 2: return "Parçalı bulutlu";
        case 3: return "Kapalı";
        case 45: return "Sisli";
        case 48: return "Kırağılı sis";
        case 51: return "Hafif çisenti";
        case 53: return "Çisenti";
        case 55: return "Yoğun çisenti";
        case 56: return "Hafif donan çisenti";
        case 57: return "Yoğun donan çisenti";
        case 61: return "Hafif yağmur";
        case 63: return "Yağmur";
        case 65: return "Şiddetli yağmur";
        case 66: return "Hafif donan yağmur";
        case 67: return "Yoğun donan yağmur";
        case 71: return "Hafif kar";
        case 73: return "Kar yağışı";
        case 75: return "Yoğun kar";
        case 77: return "Kar taneleri";
        case 80: return "Hafif sağanak";
        case 81: return "Sağanak";
        case 82: return "Şiddetli sağanak";
        case 85: return "Hafif kar sağanağı";
        case 86: return "Yoğun kar sağanağı";
        case 95: return "Gök gürültülü fırtına";
        case 96: return "Hafif dolulu fırtına";
        case 99: return "Şiddetli dolulu fırtına";
        default: return "Bulutlu";
        }
    }

    function wmoIcon(code: int, isDayTime: bool): string {
        switch (code) {
        case 0: return isDayTime ? "sunny" : "clear_night";
        case 1:
        case 2: return isDayTime ? "partly_cloudy_day" : "partly_cloudy_night";
        case 3: return "cloud";
        case 45:
        case 48: return "foggy";
        case 51:
        case 53:
        case 61: return "rainy_light";
        case 55:
        case 63:
        case 80:
        case 81: return "rainy";
        case 65:
        case 82: return "rainy_heavy";
        case 56:
        case 57:
        case 66:
        case 67: return "weather_mix";
        case 71:
        case 73:
        case 75:
        case 77:
        case 85:
        case 86: return "weather_snowy";
        case 95:
        case 96:
        case 99: return "thunderstorm";
        default: return "cloud";
        }
    }

    function _turkishShortDay(dateStr: string): string {
        if (!dateStr || dateStr.length < 10)
            return "";
        const parts = dateStr.slice(0, 10).split("-");
        if (parts.length !== 3)
            return "";
        const y = parseInt(parts[0], 10);
        const m = parseInt(parts[1], 10);
        const d = parseInt(parts[2], 10);
        if (isNaN(y) || isNaN(m) || isNaN(d))
            return "";
        const dt = new Date(y, m - 1, d, 12, 0, 0);
        const names = ["Paz", "Pzt", "Sal", "Çar", "Per", "Cum", "Cmt"];
        return names[dt.getDay()] ?? "";
    }

    function _cancelInFlight(): void {
        root._reqSeq += 1;
        requestTimer.stop();
        const xhr = root._activeXhr;
        root._activeXhr = null;
        root.loading = false;
        if (xhr) {
            try {
                xhr.abort();
            } catch (_e) {
            }
        }
    }

    function _scheduleRetry(delayMs: int): void {
        retryTimer.stop();
        if (!root.live)
            return;
        retryTimer.interval = Math.max(1000, delayMs);
        retryTimer.restart();
    }

    function _handleError(): void {
        requestTimer.stop();
        root._activeXhr = null;
        root.loading = false;
        root.failed = true;
        root.lastErrorAt = Date.now();
        root._scheduleRetry(root.retryMs);
    }

    function _requestJson(url: string, onSuccess: var): void {
        root._cancelInFlight();
        root.loading = true;
        const token = root._reqSeq;
        const xhr = new XMLHttpRequest();
        root._activeXhr = xhr;
        xhr.onreadystatechange = function() {
            if (token !== root._reqSeq)
                return;
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            requestTimer.stop();
            root._activeXhr = null;
            if (xhr.status >= 200 && xhr.status < 300) {
                let parsed = null;
                try {
                    parsed = JSON.parse(xhr.responseText);
                } catch (_e) {
                    root._handleError();
                    return;
                }
                onSuccess(parsed);
            } else {
                root._handleError();
            }
        };
        xhr.open("GET", url);
        requestTimer.interval = root.requestTimeoutMs;
        requestTimer.restart();
        try {
            xhr.send();
        } catch (_e) {
            if (token === root._reqSeq)
                root._handleError();
        }
    }

    function _fetchLocation(): void {
        const url = "http://ip-api.com/json?fields=status,city,lat,lon";
        root._requestJson(url, function(data) {
            if (!data || data.status !== "success"
                || typeof data.lat !== "number" || !isFinite(data.lat)
                || typeof data.lon !== "number" || !isFinite(data.lon)) {
                root._handleError();
                return;
            }
            root._lat = data.lat;
            root._lon = data.lon;
            root.city = (typeof data.city === "string" && data.city.trim().length > 0)
                ? data.city.trim()
                : "";
            root._hasLocation = true;
            root._fetchWeather();
        });
    }

    function _fetchWeather(): void {
        const url = "https://api.open-meteo.com/v1/forecast"
            + "?latitude=" + encodeURIComponent(String(root._lat))
            + "&longitude=" + encodeURIComponent(String(root._lon))
            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m"
            + "&hourly=weather_code,temperature_2m,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min"
            + "&timezone=auto"
            + "&forecast_days=6";
        root._requestJson(url, function(data) {
            if (!root._parseWeather(data)) {
                root._handleError();
                return;
            }
            root.loading = false;
            root.failed = false;
            root.hasData = true;
            root.lastSuccessAt = Date.now();
            root.lastErrorAt = 0;
            retryTimer.stop();
        });
    }

    function _parseWeather(data: var): bool {
        if (!data || !data.current
            || typeof data.current.temperature_2m !== "number"
            || !isFinite(data.current.temperature_2m)) {
            return false;
        }
        const cur = data.current;
        const curCode = typeof cur.weather_code === "number" ? Math.round(cur.weather_code) : 0;
        const curIsDay = cur.is_day === 1;

        root.currentTemp = Math.round(cur.temperature_2m);
        root.apparentTemp = (typeof cur.apparent_temperature === "number" && isFinite(cur.apparent_temperature))
            ? Math.round(cur.apparent_temperature)
            : root.currentTemp;
        root.humidity = (typeof cur.relative_humidity_2m === "number" && isFinite(cur.relative_humidity_2m))
            ? Math.round(cur.relative_humidity_2m)
            : 0;
        root.windSpeed = (typeof cur.wind_speed_10m === "number" && isFinite(cur.wind_speed_10m))
            ? Math.round(cur.wind_speed_10m)
            : 0;
        root.weatherCode = curCode;
        root.isDay = curIsDay;
        root.condition = root.wmoCondition(curCode);
        root.icon = root.wmoIcon(curCode, curIsDay);

        const nextHourly = [];
        const h = data.hourly;
        if (h && Array.isArray(h.time) && Array.isArray(h.temperature_2m) && Array.isArray(h.weather_code)) {
            const curHourKey = (typeof cur.time === "string" && cur.time.length >= 13)
                ? cur.time.slice(0, 13)
                : "";
            let startIdx = 0;
            if (curHourKey.length === 13) {
                for (let i = 0; i < h.time.length; ++i) {
                    const ts = String(h.time[i]);
                    if (ts.length >= 13 && ts.slice(0, 13) > curHourKey) {
                        startIdx = i;
                        break;
                    }
                }
            }
            const endIdx = Math.min(h.time.length, startIdx + 5);
            for (let i = startIdx; i < endIdx; ++i) {
                const ts = String(h.time[i]);
                const tempVal = Number(h.temperature_2m[i]);
                const codeVal = Math.round(Number(h.weather_code[i]));
                if (!isFinite(tempVal) || !isFinite(codeVal))
                    continue;
                const slotIsDay = Array.isArray(h.is_day) ? h.is_day[i] === 1 : curIsDay;
                nextHourly.push({
                    label: ts.length >= 16 ? ts.slice(11, 16) : "",
                    temp: Math.round(tempVal),
                    code: codeVal,
                    isDay: slotIsDay,
                    icon: root.wmoIcon(codeVal, slotIsDay),
                    condition: root.wmoCondition(codeVal)
                });
            }
        }
        root.hourly = nextHourly;

        const nextDaily = [];
        const d = data.daily;
        if (d && Array.isArray(d.time) && Array.isArray(d.temperature_2m_max)
            && Array.isArray(d.temperature_2m_min) && Array.isArray(d.weather_code)) {
            if (d.time.length > 0) {
                const hi0 = Number(d.temperature_2m_max[0]);
                const lo0 = Number(d.temperature_2m_min[0]);
                if (isFinite(hi0))
                    root.todayHigh = Math.round(hi0);
                if (isFinite(lo0))
                    root.todayLow = Math.round(lo0);
            }
            const endDay = Math.min(d.time.length, 6);
            for (let i = 1; i < endDay; ++i) {
                const hi = Number(d.temperature_2m_max[i]);
                const lo = Number(d.temperature_2m_min[i]);
                const codeVal = Math.round(Number(d.weather_code[i]));
                if (!isFinite(hi) || !isFinite(lo) || !isFinite(codeVal))
                    continue;
                nextDaily.push({
                    label: root._turkishShortDay(String(d.time[i])),
                    high: Math.round(hi),
                    low: Math.round(lo),
                    code: codeVal,
                    icon: root.wmoIcon(codeVal, true),
                    condition: root.wmoCondition(codeVal)
                });
            }
        }
        root.daily = nextDaily;
        return true;
    }

    function maybeFetch(): void {
        if (root.loading)
            return;
        const now = Date.now();
        if (root.hasData && (now - root.lastSuccessAt) < root.staleMs)
            return;
        if (root.lastErrorAt > 0 && (now - root.lastErrorAt) < root.retryMs) {
            root._scheduleRetry(root.retryMs - (now - root.lastErrorAt));
            return;
        }
        if (!root._hasLocation)
            root._fetchLocation();
        else
            root._fetchWeather();
    }

    onLiveChanged: {
        // A request already on its way may finish after closing, so a quick peek still fills the widget.
        if (root.live)
            root.maybeFetch();
        else
            retryTimer.stop();
    }

    // Fetched shortly after startup so the first opening is not empty. The network may come up
    // late, so it tries a few more times, then leaves it to the next opening.
    Timer {
        property int tries: 0
        running: !root.hasData && tries < 5
        repeat: true
        interval: tries === 0 ? 6000 : root.retryMs + 5000
        onTriggered: {
            tries += 1;
            root.maybeFetch();
        }
    }

    Timer {
        id: retryTimer
        repeat: false
        onTriggered: {
            if (root.live)
                root.maybeFetch();
        }
    }

    Timer {
        id: requestTimer
        repeat: false
        onTriggered: root._handleError()
    }
}
