.pragma library

// Keep the bar's metric set stable while samples change. Only the visibility
// toggles rebuild this list; live values are read by each delegate instead.
function resourceKeys(showCpuUsage, showMemoryUsage, showCpuTemperature) {
    const keys = [];
    if (showCpuUsage)
        keys.push("cpu");
    if (showMemoryUsage)
        keys.push("memory");
    if (showCpuTemperature)
        keys.push("temperature");
    return keys;
}

function percentage(value) {
    const clamped = Math.max(0, Math.min(1, Number(value) || 0));
    return Math.round(clamped * 100);
}

function percentageText(value) {
    return percentage(value) + "%";
}

function temperatureText(value, available) {
    return available ? Math.round(Number(value) || 0) + "°C" : "--°C";
}

// Only animate the disc when the displayed percentage or degree changes.
function progressFor(key, service) {
    if (key === "cpu")
        return percentage(service?.cpuUsage) / 100;
    if (key === "memory")
        return percentage(service?.memoryUsage) / 100;
    if (key === "temperature")
        return service?.temperatureAvailable
            ? Math.max(0, Math.min(100, Math.round(Number(service.cpuTemperature) || 0))) / 100
            : 0;
    return 0;
}

function textFor(key, service) {
    if (key === "cpu")
        return percentageText(service?.cpuUsage);
    if (key === "memory")
        return percentageText(service?.memoryUsage);
    if (key === "temperature")
        return temperatureText(service?.cpuTemperature,
            Boolean(service?.temperatureAvailable));
    return "";
}

function warningFor(key, service) {
    if (key === "cpu")
        return Number(service?.cpuUsage) >= 0.9;
    if (key === "memory")
        return Number(service?.memoryUsage) >= 0.9;
    if (key === "temperature")
        return Boolean(service?.temperatureAvailable)
            && Number(service?.cpuTemperature) >= 85;
    return false;
}

function iconFor(key) {
    if (key === "cpu")
        return "󰻠";
    if (key === "memory")
        return "󰍛";
    if (key === "temperature")
        return "󰔏";
    return "󰍛";
}

function reservedTextWidthFor(key, percentageWidth, temperatureWidth) {
    return key === "temperature" ? temperatureWidth : percentageWidth;
}
