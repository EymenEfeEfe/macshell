// Place large windows first. Candidate positions touch a boundary, another
// window's clearance rectangle, or the original centre on either axis.
function arrange(windows, width, height) {
    const result = {}
    const sorted = windows.slice().sort((a,b) => b.g.width*b.g.height-a.g.width*a.g.height)
    for (let s = 0.9; s > 0.0001; s *= 0.92) {
        const placed = []
        for (const item of sorted) {
            const g = item.g, w = g.width*s, h = g.height*s
            const right = width-60-w, bottom = height-50-h
            const cx = g.x+(g.width-w)/2, cy = g.y+(g.height-h)/2
            const xs = [60,right,Math.max(60,Math.min(right,cx))]
            const ys = [160,bottom,Math.max(160,Math.min(bottom,cy))]
            for (const p of placed) {
                xs.push(p.x+p.w+28,p.x-w-28)
                ys.push(p.y+p.h+28,p.y-h-28)
            }
            let best, cost = Infinity
            for (const x of xs) for (const y of ys) {
                const distance = (x-cx)**2+(y-cy)**2
                if (distance >= cost || x<60 || x>right || y<160 || y>bottom) continue
                if (placed.some(p => x<p.x+p.w+27.999 && x+w+27.999>p.x &&
                                     y<p.y+p.h+27.999 && y+h+27.999>p.y)) continue
                best = {x,y,w,h}
                cost = distance
            }
            if (!best) break
            placed.push(best)
            result[item.id] = best
        }
        if (placed.length === sorted.length) break
    }
    return result
}
