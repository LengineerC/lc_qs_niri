.pragma library

// Qt's h/hh are 12-hour fields only when the format also contains a period.
// Consume quoted literals (including doubled quotes) before matching tokens.
const clockTokens = /'(?:[^']|'')*'|[Aa][Pp]?|hh?|HH?/g;

function isTwelveHour(format) {
    const tokens = format.match(clockTokens) || [];
    return tokens.some(token => token[0] === "h")
        && tokens.some(token => /^[Aa]/.test(token));
}

function withHourCycle(format, twelve) {
    let hasHour = false;
    let hasPeriod = false;
    let result = format.replace(clockTokens, token => {
        if (token[0] === "'")
            return token;
        if (/^[Aa]/.test(token)) {
            hasPeriod = true;
            return twelve ? token : "";
        }
        hasHour = true;
        return twelve ? token.toLowerCase() : token.toUpperCase();
    });
    if (!hasHour)
        return twelve ? "hh:mm AP" : "HH:mm";
    if (twelve && !hasPeriod)
        result += " AP";
    if (!twelve && hasPeriod)
        result = result.replace(/'(?:[^']|'')*'| {2,}/g, part => part[0] === "'" ? part : " ");
    return result.trim();
}

function twelveHour(date, padded) {
    const hour = String(date.getHours() % 12 || 12);
    return padded ? hour.padStart(2, "0") : hour;
}

// The vertical bar formats each line separately, so its hour loses the AP token.
function verticalField(field, date) {
    return field.replace(clockTokens, token => token[0] === "h"
        ? twelveHour(date, token.length === 2) : token);
}
