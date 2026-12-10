.pragma library

function overlapLength(start, size, otherStart, otherSize) {
    return Math.min(start + size, otherStart + otherSize)
        - Math.max(start, otherStart);
}

function sharedEdge(output, neighbor) {
    if (overlapLength(output.y, output.logicalHeight,
            neighbor.y, neighbor.logicalHeight) > 0) {
        if (output.x + output.logicalWidth === neighbor.x)
            return "right";
        if (neighbor.x + neighbor.logicalWidth === output.x)
            return "left";
    }
    if (overlapLength(output.x, output.logicalWidth,
            neighbor.x, neighbor.logicalWidth) > 0) {
        if (output.y + output.logicalHeight === neighbor.y)
            return "bottom";
        if (neighbor.y + neighbor.logicalHeight === output.y)
            return "top";
    }
    return "";
}

function keepOverlap(position, size, neighborPosition, neighborSize, previousOverlap) {
    const overlap = Math.min(previousOverlap, size, neighborSize);
    return Math.max(position - neighborSize + overlap,
        Math.min(position + size - overlap, neighborPosition));
}

function followEdge(output, neighbor, oldOutput, oldNeighbor, edge) {
    const x = output.x + oldNeighbor.x - oldOutput.x;
    const y = output.y + oldNeighbor.y - oldOutput.y;
    if (edge === "right" || edge === "left") {
        return {
            x: edge === "right" ? output.x + output.logicalWidth
                : output.x - neighbor.logicalWidth,
            y: keepOverlap(output.y, output.logicalHeight,
                y, neighbor.logicalHeight, overlapLength(oldOutput.y,
                    oldOutput.logicalHeight, oldNeighbor.y, oldNeighbor.logicalHeight))
        };
    }
    return {
        x: keepOverlap(output.x, output.logicalWidth,
            x, neighbor.logicalWidth, overlapLength(oldOutput.x,
                oldOutput.logicalWidth, oldNeighbor.x, oldNeighbor.logicalWidth)),
        y: edge === "bottom" ? output.y + output.logicalHeight
            : output.y - neighbor.logicalHeight
    };
}

function positionsAfterResize(before, after, resized) {
    const previous = new Map(before.filter(output => output.enabled)
        .map(output => [output.name, output]));
    const current = new Map(after.filter(output => output.enabled)
        .map(output => [output.name, output]));
    const original = previous.get(resized.name);
    const actual = current.get(resized.name);
    if (!original || !actual
            || (original.logicalWidth === actual.logicalWidth
                && original.logicalHeight === actual.logicalHeight))
        return [];

    // Anchor the resized screen at its requested position. Niri may have
    // temporarily placed it elsewhere if the previous coordinates overlap.
    const anchor = resized.automaticPosition ? actual
        : Object.assign({}, actual, { x: resized.x, y: resized.y });
    const placed = [anchor];
    const remaining = new Map(previous);
    remaining.delete(anchor.name);
    const moves = [];
    for (let index = 0; index < placed.length; index++) {
        const output = placed[index];
        for (const [name, oldNeighbor] of remaining) {
            const neighbor = current.get(name);
            const edge = sharedEdge(previous.get(output.name), oldNeighbor);
            if (!neighbor || !edge)
                continue;
            const position = followEdge(output, neighbor,
                previous.get(output.name), oldNeighbor, edge);
            const next = Object.assign({}, neighbor, position);
            if (placed.some(other =>
                    overlapLength(next.x, next.logicalWidth, other.x, other.logicalWidth) > 0
                    && overlapLength(next.y, next.logicalHeight, other.y, other.logicalHeight) > 0))
                continue;
            placed.push(next);
            remaining.delete(name);
            // Update the configured position even if niri's overlap fallback
            // temporarily put this screen at the correct coordinates.
            if (next.x !== neighbor.x || next.y !== neighbor.y
                    || (!oldNeighbor.automaticPosition
                        && (next.x !== oldNeighbor.x || next.y !== oldNeighbor.y)))
                moves.push(next);
        }
    }
    return moves;
}
