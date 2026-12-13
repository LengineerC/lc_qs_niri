.pragma library

const roles = ["primary", "secondary", "tertiary",
    "primary_container", "secondary_container", "tertiary_container"];

function hex(value, allowAlpha = false) {
    if (typeof value !== "string")
        return "";
    const digits = value.trim().replace(/^#/, "");
    if (/^[0-9a-f]{6}$/i.test(digits) || (allowAlpha && /^[0-9a-f]{8}$/i.test(digits)))
        return "#" + digits.toLowerCase();
    return "";
}

function sanitizedOverrides(saved) {
    const result = { light: {}, dark: {} };
    for (const mode of ["light", "dark"]) {
        for (const role of roles) {
            const color = hex(saved?.[mode]?.[role], true);
            if (color)
                result[mode][role] = color;
        }
    }
    return result;
}
