.pragma library

const engines = [
    { id: "google", label: "Google", url: "https://www.google.com/search?q=" },
    { id: "bing", label: "Bing", url: "https://www.bing.com/search?q=" },
    { id: "baidu", label: "Baidu", labelKey: "spotlightEngineBaidu",
        url: "https://www.baidu.com/s?wd=" }
];

function engineFor(id) {
    return engines.find(engine => engine.id === id) ?? engines[0];
}
