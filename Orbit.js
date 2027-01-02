function index(position, count) {
    return count ? ((Math.round(position) % count) + count) % count : -1
}

function windows(clients) {
    const rank = w => w.focusHistoryID >= 0 ? w.focusHistoryID : Infinity
    return clients.filter(w => w.mapped && !w.hidden && w.workspace?.id > 0
                          && !w.tags?.includes("canvas-ignore"))
                  .sort((a,b) => rank(a)-rank(b))
}

// Camera looks down on a circular orbit, with a slight clockwise roll.
function pose(i, count, phase, spin) {
    if (count < 2 || (i-phase)%count === 0) return { x:0, y:0, z:0, center:1, yaw:0 }
    const d = ((i-phase)%count+count)%count
    const radius = Math.min(1,d,count-d)
    const ring = radius*radius*(3-2*radius)
    // Keep entering and leaving windows on opposite sides of the gap.
    const slot = Math.max(1,Math.min(count-1,d))
    const angle = spin + (.5-slot)*2*Math.PI/(count-1)
                + (count === 2 ? Math.PI*(d-1) - 1.15 : 0)
    const distance = (count === 2 ? 338 : 236)*ring
    const tilt = count === 2 ? .84 : .58
    const x = Math.sin(angle)*distance
    const front = Math.cos(angle)*distance
    const y = front*Math.sin(tilt)
    return {
        x: x*Math.cos(.14)-y*Math.sin(.14),
        y: x*Math.sin(.14)+y*Math.cos(.14),
        z: front*Math.cos(tilt),
        yaw: -.54*Math.sin(angle)*ring,
        center: 1-ring
    }
}

// Clients are reported in world coordinates. Canvas projects those coordinates
// to the screen without resizing the actual application windows.
function windowRect(client, monitor, camera) {
    const mx = monitor?.x ?? 0, my = monitor?.y ?? 0
    const rect = {x:client.at[0]-mx, y:client.at[1]-my, w:client.size[0], h:client.size[1]}
    if (!client.pinned && client.workspace?.id === monitor?.activeWorkspace?.id
            && (!camera?.workspace || camera.workspace === client.workspace?.id)
            && camera?.active && camera.monitorX === mx && camera.monitorY === my
            && Number.isFinite(camera.scale) && camera.scale > 0
            && Number.isFinite(camera.x) && Number.isFinite(camera.y)) {
        return {x:rect.x*camera.scale+camera.x, y:rect.y*camera.scale+camera.y,
                w:rect.w*camera.scale, h:rect.h*camera.scale}
    }
    return rect
}

function intersects(client, monitor) {
    if (!client?.at || !client.size || !monitor) return false
    const x = client.at[0]-monitor.x
    const y = client.at[1]-monitor.y
    return x+client.size[0] > 0 && y+client.size[1] > 0
        && x < monitor.width/monitor.scale && y < monitor.height/monitor.scale
}

function canvasMember(client) {
    return !!client?.tags?.some(tag => tag === "canvas-tiled" || tag.startsWith("canvas-float_"))
}

function focusCommand(confirm, card, centerScript) {
    if (!confirm || !card || !/^0x[0-9a-f]+$/i.test(card.address)) return null
    const focus = 'hl.dsp.focus({window="address:' + card.address + '"})'
    if (!centerScript || !card.canvas || !card.floating || card.pinned)
        return ["hyprctl","dispatch",focus]

    // A mouse click cancels the infinite desktop's pending Tab gesture.
    // Wait for focus and skip stale requests if the selected window changed.
    return ["sh","-c",
        'hyprctl dispatch "$1" && ' +
        'test "$(hyprctl -j activewindow | jq -r .address)" = "$2" && ' +
        'exec python3 "$3" "$2"',
        "saturn",focus,card.address,centerScript]
}
