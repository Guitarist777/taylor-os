// The clock card, top left: big time, date on the right (mockup: 380 wide, radius 22, glass). Above the date, her
// greeting (her ask 2026-11-29, Momentum's): "Good afternoon, Jessica.", her first name from her account.
// Under them, one line of sky and weather (her dream brief, 2026-12-03): "Clear, 41° · sunset was 4:46". The same keyless
// Open-Meteo spot the sky uses, asked every 15 minutes; until it answers (or with no internet) the line is simply not shown.
import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: win
    property QtObject theme
    property real arrive: 1           // her arrival after signing in (shell.qml): 0 hidden, 1 in place
    property string greetName: ""     // her first name (taylor-quote, from her account)
    anchors { top: true; left: true }
    margins { top: 40; left: 40 }
    implicitWidth: 380
    implicitHeight: 116
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "taylor-clock"

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ---- the sky and weather line ----
    property var wx: null            // { temp, code, isDay, sunrise: Date, sunset: Date }
    function wxWord(c, day) {
        if (c === 0) return day ? "Sunny" : "Clear";
        if (c === 1) return day ? "Mostly sunny" : "Mostly clear";
        if (c === 2) return "Partly cloudy";
        if (c === 3) return "Cloudy";
        if (c === 45 || c === 48) return "Foggy";
        if (c >= 51 && c <= 57) return "Drizzle";
        if (c >= 61 && c <= 67) return "Rain";
        if (c >= 71 && c <= 77) return "Snow";
        if (c >= 80 && c <= 82) return "Showers";
        if (c === 85 || c === 86) return "Snow showers";
        if (c >= 95) return "Storms";
        return "";
    }
    function hm(d) { return Qt.formatDateTime(d, "h:mm AP").replace(/\s*[AP]M$/i, ""); }
    readonly property string skyLine: {
        const w = win.wx;
        if (!w) return "";
        const now = clock.date;
        let sun = "";
        if (w.sunrise && now < w.sunrise) sun = "sunrise " + hm(w.sunrise);
        else if (w.sunset && now < w.sunset) sun = "sunset " + hm(w.sunset);
        else if (w.sunset) sun = "sunset was " + hm(w.sunset);
        const word = wxWord(w.code, w.isDay);
        return (word ? word + ", " : "") + Math.round(w.temp) + "\u00B0" + (sun ? " \u00B7 " + sun : "");
    }
    function fetchWx() {
        const req = new XMLHttpRequest();
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE) return;
            try {
                const j = JSON.parse(req.responseText);
                const t = (s) => { const m = /^(\d+)-(\d+)-(\d+)T(\d+):(\d+)/.exec(s || ""); return m ? new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5]) : null; };
                win.wx = { temp: j.current.temperature_2m, code: j.current.weather_code, isDay: j.current.is_day === 1,
                           sunrise: t(j.daily.sunrise[0]), sunset: t(j.daily.sunset[0]) };
                console.info("taylor-clock: weather " + win.skyLine);
            } catch (e) {
                console.info("taylor-clock: weather not read (status " + req.status + ")");
            }
        };
        req.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=38.9&longitude=-77.04&current=temperature_2m,weather_code,is_day"
                 + "&daily=sunrise,sunset&forecast_days=1&temperature_unit=fahrenheit&timezone=America%2FNew_York");
        req.send();
    }
    Timer { interval: 15 * 60 * 1000; repeat: true; running: true; triggeredOnStart: true; onTriggered: win.fetchWx() }

    Rectangle {
        anchors.fill: parent
        opacity: win.arrive
        transform: Translate { x: -(1 - win.arrive) * 80 }   // slides in from the left
        radius: 22
        color: win.theme.glass
        border.color: win.theme.line
        border.width: 1

        Text {
            anchors { left: parent.left; leftMargin: 24; top: parent.top; topMargin: 14 }
            text: Qt.formatDateTime(clock.date, "h:mm AP").replace(/\s*[AP]M$/i, "")   // 12-hour, no AM/PM (as in the mockup)
            font.family: win.theme.sans
            font.weight: Font.Light
            font.pixelSize: 46
            color: win.theme.text
        }
        Text {
            objectName: "greeting"
            anchors { right: parent.right; rightMargin: 24; top: parent.top; topMargin: 20 }
            text: {
                const h = clock.date.getHours();
                const part = h < 5 ? "Good evening" : h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : "Good evening";
                return part + (win.greetName ? ", " + win.greetName : "") + ".";
            }
            font.family: win.theme.sans
            font.pixelSize: 13
            color: win.theme.text
            opacity: 0.85
        }
        Text {
            anchors { right: parent.right; rightMargin: 24; top: parent.top; topMargin: 44 }
            text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
            font.family: win.theme.sans
            font.pixelSize: 13
            color: win.theme.muted
        }
        Row {
            objectName: "skyLine"
            visible: win.skyLine !== ""
            anchors { left: parent.left; leftMargin: 24; bottom: parent.bottom; bottomMargin: 18 }
            spacing: 9
            Rectangle { width: 6; height: 6; radius: 3; color: win.theme.accent; anchors.verticalCenter: parent.verticalCenter }
            Text { text: win.skyLine; font.family: win.theme.sans; font.pixelSize: 13; color: win.theme.text; opacity: 0.85 }
        }
    }
}
