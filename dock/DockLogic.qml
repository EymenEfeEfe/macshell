import qs.common
import QtQuick
import Quickshell
import Quickshell.Wayland

QtObject {
    id: root

    function resolveIcon(icon: string): string {
        if (!icon)
            return "";
        if (icon.startsWith("file://") || icon.startsWith("qrc://"))
            return icon;
        if (icon.startsWith("/"))
            return "file://" + icon;
        return Quickshell.iconPath(Wins.macIcons[icon] || icon, true);
    }

    function lookupEntry(idOrClass: string): DesktopEntry {
        if (!idOrClass)
            return null;
        const raw = idOrClass.trim();
        if (raw.length === 0)
            return null;
        const clean = raw.endsWith(".desktop") ? raw.slice(0, -8) : raw;
        let entry = DesktopEntries.byId(raw);
        if (!entry && clean !== raw)
            entry = DesktopEntries.byId(clean);
        if (!entry)
            entry = DesktopEntries.heuristicLookup(raw);
        if (!entry && clean !== raw)
            entry = DesktopEntries.heuristicLookup(clean);
        return entry;
    }

    function launchEntry(entry: DesktopEntry): bool {
        if (!entry)
            return false;
        if (entry.runInTerminal) {
            Quickshell.execDetached({
                command: ["kitty", ...entry.command],
                workingDirectory: entry.workingDirectory
            });
        } else {
            entry.execute();
        }
        return true;
    }

    function _entryMatchesToplevel(entry: DesktopEntry, appId: string, resolved: DesktopEntry): bool {
        if (!entry)
            return false;
        const lowApp = appId.toLowerCase();
        const cleanApp = lowApp.endsWith(".desktop") ? lowApp.slice(0, -8) : lowApp;
        const entryId = (entry.id || "").toLowerCase();
        const cleanId = entryId.endsWith(".desktop") ? entryId.slice(0, -8) : entryId;
        if (cleanApp.length > 0 && cleanApp === cleanId)
            return true;
        if (entry.startupClass && entry.startupClass.toLowerCase() === lowApp)
            return true;
        if (resolved && resolved.id === entry.id)
            return true;
        return false;
    }

    // Returns { structure: [...], stateByKey: {...}, signature: string, restingWidth: real }
    function buildModel(pinnedIds: var, iconSize: int, gap: int, dividerWidth: int, padX: int): var {
        const pinnedItems = [];
        const seenPinnedKeys = ({});
        for (let i = 0; i < pinnedIds.length; ++i) {
            const pid = pinnedIds[i];
            const entry = root.lookupEntry(pid);
            if (!entry)
                continue;
            const key = "pin:" + entry.id;
            if (seenPinnedKeys[key])
                continue;
            seenPinnedKeys[key] = true;
            pinnedItems.push({
                kind: "app",
                key: key,
                pinned: true,
                name: entry.name || pid,
                iconPath: root.resolveIcon(entry.icon),
                entry: entry
            });
        }

        const stateByKey = ({});
        for (let i = 0; i < pinnedItems.length; ++i) {
            stateByKey[pinnedItems[i].key] = { windows: [], active: false };
        }

        const otherOrder = [];
        const otherMap = ({});
        const toplevels = Wins.all;
        for (let i = 0; i < toplevels.length; ++i) {
            const tl = toplevels[i];
            if (!tl)
                continue;
            const appId = Wins.appId(tl);
            if (appId.length === 0)
                continue;
            const resolved = root.lookupEntry(appId);

            let matchedPinned = null;
            for (let p = 0; p < pinnedItems.length; ++p) {
                if (root._entryMatchesToplevel(pinnedItems[p].entry, appId, resolved)) {
                    matchedPinned = pinnedItems[p];
                    break;
                }
            }

            if (matchedPinned) {
                const st = stateByKey[matchedPinned.key];
                st.windows.push(tl);
                if (tl === Wins.active)
                    st.active = true;
                continue;
            }

            const otherKey = "run:" + (resolved ? resolved.id : appId.toLowerCase());
            if (!otherMap[otherKey]) {
                otherOrder.push(otherKey);
                otherMap[otherKey] = {
                    kind: "app",
                    key: otherKey,
                    pinned: false,
                    name: resolved ? resolved.name : appId,
                    iconPath: resolved ? root.resolveIcon(resolved.icon) : root.resolveIcon(appId),
                    entry: resolved
                };
                stateByKey[otherKey] = { windows: [], active: false };
            }
            const ost = stateByKey[otherKey];
            ost.windows.push(tl);
            if (tl === Wins.active)
                ost.active = true;
        }

        const rawItems = [];
        for (let i = 0; i < pinnedItems.length; ++i)
            rawItems.push(pinnedItems[i]);

        if (pinnedItems.length > 0 && otherOrder.length > 0) {
            rawItems.push({ kind: "divider", key: "div:running" });
        }

        for (let i = 0; i < otherOrder.length; ++i)
            rawItems.push(otherMap[otherOrder[i]]);

        if (rawItems.length > 0) {
            rawItems.push({ kind: "divider", key: "div:spotlight" });
        }

        rawItems.push({
            kind: "spotlight",
            key: "spotlight",
            pinned: false,
            name: "Spotlight",
            iconPath: "",
            entry: null
        });

        rawItems.push({kind: "divider", key: "div:files"})
        for (const w of Wins.minimized) {
            if (w) rawItems.push({kind: "min", key: "min:" + w.address, win: w,
                                  name: w.title, iconPath: Wins.icon(w)})
        }
        rawItems.push({kind: "downloads", key: "downloads", name: "İndirilenler",
                       iconPath: resolveIcon("folder-download")})
        rawItems.push({kind: "trash", key: "trash", name: "Çöp Sepeti"})

        // Compute resting center X of every item relative to the dock's horizontal center.
        let totalW = 0;
        const widths = [];
        for (let i = 0; i < rawItems.length; ++i) {
            const w = rawItems[i].kind === "divider" ? dividerWidth : iconSize;
            widths.push(w);
            totalW += w;
            if (i < rawItems.length - 1)
                totalW += gap;
        }

        const structure = [];
        const sigParts = [];
        let cursorX = -totalW * 0.5;
        for (let i = 0; i < rawItems.length; ++i) {
            const it = rawItems[i];
            const w = widths[i];
            structure.push(Object.assign({}, it, { restRelCenterX: cursorX + w * 0.5 }));
            sigParts.push(it.key);
            cursorX += w + gap;
        }

        return {
            structure: structure,
            stateByKey: stateByKey,
            signature: sigParts.join("|"),
            restingWidth: totalW + padX * 2
        };
    }
}
