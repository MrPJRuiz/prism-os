pragma Singleton

import QtQuick
import PrismOS.UI as UI

// Read the active regional preference, including changes since sign-in.
QtObject {
    readonly property var dateLocale: Qt.locale(UI.RegionFormat.time)

    readonly property string datePattern: dateLocale.dateFormat(Locale.ShortFormat).replace(/y+/, "yyyy")

    function time(date, seconds = false) {
        return dateLocale.toString(date, seconds ? UI.TimeFormat.secondsFormat : UI.TimeFormat.shortFormat);
    }

    // Whether times carry AM or PM, from the clock chosen or the regional
    // format's own.
    function twelveHour() {
        return /a/i.test(UI.TimeFormat.shortFormat.replace(/'[^']*'/g, ""));
    }

    function longDate(date) {
        return date.toLocaleDateString(dateLocale, UI.RegionFormat.weekdayAndDay);
    }

    function shortDate(date) {
        return date.toLocaleDateString(dateLocale, datePattern);
    }

    function timestamp(seconds, showSeconds = false) {
        const date = new Date(seconds * 1000);
        return qsTr("%1 at %2").arg(shortDate(date)).arg(time(date, showSeconds));
    }

    function dayMonth(date) {
        return date.toLocaleDateString(dateLocale, UI.RegionFormat.dayAndMonth.replace("MMMM", "MMM"));
    }

    // one is the whole phrase for 1 ("1 minute"); many is a qsTr("%n minutes", "", n)
    // numerus string, so languages with more than two plural forms get theirs.
    function count(n, one, many) {
        return n === 1 ? one : many;
    }

    // "today", "yesterday", "Tuesday" within the week, then "21 October".
    // "today" and "yesterday" stay in English because callers compare
    // them; dayText() and dayTitle() are the words to show.
    function day(date) {
        if (!isValid(date)) {
            return "";
        }
        const now = new Date();
        const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const then = new Date(date.getFullYear(), date.getMonth(), date.getDate());
        const diff = Math.round((midnight - then) / 86400000);
        if (diff <= 0) {
            return "today";
        }
        if (diff === 1) {
            return "yesterday";
        }
        if (diff < 7) {
            return date.toLocaleDateString(dateLocale, "dddd");
        }
        return date.toLocaleDateString(dateLocale, date.getFullYear() === now.getFullYear()
            ? UI.RegionFormat.dayAndMonth : UI.RegionFormat.dayMonthYear);
    }

    // day() for the middle of a sentence: "today", "yesterday", "Tuesday".
    function dayText(date) {
        const d = day(date);
        return d === "today" ? qsTr("today") : d === "yesterday" ? qsTr("yesterday") : d;
    }

    // day() at the start of a line: "Today", "Yesterday", "Tuesday".
    function dayTitle(date) {
        const d = day(date);
        return d === "today" ? qsTr("Today") : d === "yesterday" ? qsTr("Yesterday") : d.charAt(0).toUpperCase() + d.slice(1);
    }

    // "today at 13:10", "yesterday at 13:10", "on Tuesday at 13:10".
    function dayAndTime(date) {
        const d = day(date);
        return d === "today" ? qsTr("today at %1").arg(time(date))
            : d === "yesterday" ? qsTr("yesterday at %1").arg(time(date))
            : qsTr("on %1 at %2").arg(d).arg(time(date));
    }

    function isValid(date) {
        return date instanceof Date && !isNaN(date.getTime());
    }

    // "just now", "10 minutes ago", "today at 13:10", "06/11/2026 at 13:10"
    function ago(date) {
        if (!isValid(date)) {
            return "";
        }
        const now = new Date();
        const minutes = Math.floor((now - date) / 60000);
        if (minutes < 1) {
            return qsTr("just now");
        }
        if (minutes < 60) {
            return minutes === 1 ? qsTr("1 minute ago") : qsTr("%1 minutes ago").arg(minutes);
        }
        const sameDay = now.toDateString() === date.toDateString();
        if (sameDay) {
            return qsTr("today at %1").arg(time(date));
        }
        const yesterday = new Date(now.getTime() - 86400000);
        if (yesterday.toDateString() === date.toDateString()) {
            return qsTr("yesterday at %1").arg(time(date));
        }
        return qsTr("%1 at %2").arg(shortDate(date)).arg(time(date));
    }
}
