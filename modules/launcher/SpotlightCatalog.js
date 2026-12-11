.pragma library

const rail = [
    { id: "apps", key: "spotlightResults", icon: "󰀻" },
    { id: "commands", key: "spotlightCommands", icon: "󰘳" },
    { id: "clipboard", key: "clipboard", icon: "󰅍" },
    { id: "files", key: "spotlightFiles", icon: "󰈔" }
];

const commands = [
    ["default", "spotlight", "󰍉", "search"],
    ["apps", "spotlightResults", "󰀻", "apps"],
    ["commands", "spotlightCommands", "󰘳", "commands"],
    ["clipboard", "clipboard", "󰅍", "clipboard"],
    ["files", "spotlightFiles", "󰈔", "files"],
    ["web", "spotlightWeb", "󰖟", "web", "search"],
    ["calc", "spotlightCalculator", "󰃬", "calc"],
    ["fx", "spotlightCurrency", "󰆼", "currency", "currency"],
    ["time", "spotlightTime", "󰥔", "time", "tz"],
    ["find-settings", "spotlightFindSettings", "󰒓", "settings"],
    ["actions", "spotlightActions", "󰐊", "actions"],
    ["light", "spotlightLight", "󰖙", "light"],
    ["dark", "spotlightDark", "󰖔", "dark"],
    ["settings", "settings", "󰒓", "open-settings"],
    ["map", "spotlightMap", "󰍎", "map"],
    ["list", "spotlightList", "󰷐", "list"],
    ["grid", "spotlightGrid", "󰀻", "grid"],
    ["smart", "spotlightSmart", "󰓅", "smart"],
    ["most-used", "spotlightMostUsed", "󰄬", "most-used"],
    ["recent", "spotlightRecent", "󰋚", "recent", "recently-used"],
    ["name", "spotlightName", "󰒺", "name"],
    ["compact", "spotlightCompact", "󰘎", "compact"],
    ["detail", "spotlightDetail", "󰋼", "detail", "details"]
];

const settings = [
    ["quickSettings", "quickSettings", "󰒓", "bar panel 任务栏 动画 频谱 spectrum"],
    ["system", "networkDevices", "󰖩", "wireless wifi audio bluetooth 网络 蓝牙 音频"],
    ["style", "style", "󰏘", "theme color matugen glass appearance 主题 外观 毛玻璃"],
    ["displays", "displaySettings", "󰍹", "monitor resolution scale 分辨率 缩放 显示器"],
    ["orbit", "spotlightOrbitSettings", "󰩛", "radial menu 环形 菜单"],
    ["dock", "dockSettings", "󰀻", "launcher animation auto hide 启动栏 隐藏 动画"],
    ["power", "powerManagement", "󰚥", "TLP battery 续航 电池"],
    ["section-userProfile", "userProfile", "󰀄", "avatar 头像"],
    ["section-weatherLocation", "weatherLocation", "󰖐", "location coordinates 地图 位置"],
    ["section-language", "language", "󰗊", "locale 中文 English"],
    ["section-spotlightSearchEngine", "spotlightSearchEngine", "󰖟", "spotlight web Google Bing Baidu 百度 网页"],
    ["section-appearance", "appearance", "󰏘", "bar corners glass 布局 毛玻璃 圆角"],
    ["section-niriWorkspaceSettings", "niriWorkspaceSettings", "󰕰", "workspace overview 总览 工作区"],
    ["section-desktopSpectrum", "desktopSpectrum", "󰝚", "visualizer cava audio 波形 频谱"],
    ["section-barFontSize", "barFontSize", "󰛖", "font scaling 字体 缩放"],
    ["section-shadow", "shadow", "󰹑", "blur 阴影"],
    ["section-animation", "animation", "󰑮", "easing bezier 贝塞尔 动画"],
    ["section-clock", "clock", "󰥔", "time date 日期 时间"],
    ["section-clipboardStorage", "clipboardStorage", "󰅍", "clipboard history 剪切板"],
    ["section-notifications", "notifications", "󰂚", "notify toast 通知"],
    ["section-performanceMonitor", "performanceMonitor", "󰍛", "cpu memory 资源 内存"]
];

const actions = [
    ["monitor", "systemMonitor", "󰍛", "resources 资源 进程"],
    ["clipboard-window", "clipboard", "󰅍", "clipboard 剪贴板"],
    ["overview", "spotlightOverview", "󰕰", "niri workspace 工作区"],
    ["power", "powerManagement", "󰚥", "battery TLP 电池"],
    ["light", "spotlightLight", "󰖙", "theme 主题"],
    ["dark", "spotlightDark", "󰖔", "theme 主题"],
    ["map", "spotlightMap", "󰍎", "weather location 天气 位置"]
];

function command(name) {
    return commands.find(entry => entry[0] === name || entry[4] === name);
}

function isPresentation(action) {
    return ["list", "grid", "smart", "most-used", "recent", "name",
        "compact", "detail"].includes(action);
}

function matches(values, query) {
    const text = values.filter(Boolean).join(" ").toLocaleLowerCase();
    return query.toLocaleLowerCase().split(/\s+/).every(part => text.includes(part));
}

function literal(query) {
    return /^\\[/>]/.test(query) ? query.slice(1) : query;
}
