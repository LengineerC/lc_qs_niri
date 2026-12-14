.pragma library

function resolve(states, state, level, pluggedIn, idle, kernelData, limit) {
    let percentage = Number.isFinite(level) ? Math.max(0, Math.min(1, level)) : 0;
    if (!pluggedIn || state === states.Discharging || state === states.Empty)
        return { state, percentage, atLimit: false };

    const status = /^POWER_SUPPLY_STATUS=(.+)$/m.exec(kernelData)?.[1];
    const capacity = Number(/^POWER_SUPPLY_CAPACITY=(\d+)$/m.exec(kernelData)?.[1]);
    if (capacity >= 0 && capacity <= 100)
        percentage = capacity / 100;

    if (status === "Discharging")
        return { state: states.Discharging, percentage, atLimit: false };

    const full = status === "Full" || state === states.FullyCharged
        || /^POWER_SUPPLY_CAPACITY_LEVEL=Full$/m.test(kernelData);
    const stopped = status === "Not charging" || state === states.PendingCharge;
    // sysfs reports microwatts and microamps. A live reading from either
    // sensor rules out inferring a stopped charge from an idle UPower rate.
    const power = Number(/^POWER_SUPPLY_POWER_NOW=(-?\d+)$/m.exec(kernelData)?.[1]);
    const current = Number(/^POWER_SUPPLY_CURRENT_NOW=(-?\d+)$/m.exec(kernelData)?.[1]);
    const noFlow = idle && (!Number.isFinite(power) || Math.abs(power) < 100000)
        && (!Number.isFinite(current) || current === 0);
    const atLimit = limit > 0 && limit < 100 && Math.round(percentage * 100) >= limit
        && (stopped || full || noFlow);

    if (atLimit) {
        state = states.PendingCharge;
    } else if (full || (percentage >= 0.99 && (stopped || noFlow))) {
        state = states.FullyCharged;
    } else if (stopped || (state === states.Charging && noFlow && (power === 0 || current === 0))) {
        state = states.PendingCharge;
    }
    return { state, percentage, atLimit };
}
