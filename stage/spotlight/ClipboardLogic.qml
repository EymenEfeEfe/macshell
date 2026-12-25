import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    visible: false
    width: 0
    height: 0

    property var allEntries: []
    property var filteredEntries: []
    property bool loading: false
    property bool unavailable: false
    property var thumbPaths: ({})
    property string query: ""

    readonly property string thumbDir: Quickshell.cachePath("kabuk-clipthumbs")

    property bool _sawExit: false
    property bool _pendingReload: false
    property var _deleteQueue: []
    property string _activeDeleteLine: ""
    property var _thumbQueue: []
    property var _thumbPending: ({})
    property string _activeThumbId: ""
    property string _activeThumbExt: ""
    property bool _createdThumbs: false
    property bool _closed: true

    function foldTurkish(s: string): string {
        if (!s)
            return "";
        return s
            .replace(/İ/g, "i")
            .replace(/I/g, "i")
            .replace(/ı/g, "i")
            .replace(/Ş/g, "s")
            .replace(/ş/g, "s")
            .replace(/Ğ/g, "g")
            .replace(/ğ/g, "g")
            .replace(/Ü/g, "u")
            .replace(/ü/g, "u")
            .replace(/Ö/g, "o")
            .replace(/ö/g, "o")
            .replace(/Ç/g, "c")
            .replace(/ç/g, "c")
            .toLowerCase()
            .replace(/\u0307/g, "");
    }

    function parseLine(raw: string): var {
        const tab = raw.indexOf("\t");
        if (tab <= 0)
            return null;
        const id = raw.slice(0, tab);
        const preview = raw.slice(tab + 1);
        if (id.length === 0)
            return null;

        let isImage = false;
        let isRaster = false;
        let isBinary = false;
        let ext = "img";
        let title = "";
        let subtitle = "";
        let display = preview.replace(/\s+/g, " ").trim();

        const binMatch = preview.match(/^\[\[\s*binary data\s+(.+?)\s*\]\]$/i);
        if (binMatch) {
            isBinary = true;
            const tokens = binMatch[1].trim().split(/\s+/);
            const imageExts = {
                png: "PNG",
                jpg: "JPG",
                jpeg: "JPEG",
                webp: "WEBP",
                gif: "GIF",
                bmp: "BMP",
                svg: "SVG",
                tiff: "TIFF",
                avif: "AVIF",
                ico: "ICO"
            };
            const rasterExts = {
                png: "png",
                jpg: "jpg",
                jpeg: "jpeg",
                webp: "webp",
                gif: "gif",
                bmp: "bmp",
                tiff: "tiff",
                avif: "avif",
                ico: "ico"
            };
            let sizePart = "";
            let fmtPart = "";
            let dimPart = "";
            for (let i = 0; i < tokens.length; ++i) {
                const tok = tokens[i];
                const low = tok.toLowerCase();
                if (imageExts[low]) {
                    isImage = true;
                    fmtPart = imageExts[low];
                    if (rasterExts[low]) {
                        isRaster = true;
                        ext = rasterExts[low];
                    }
                } else if (/^\d+x\d+$/i.test(tok)) {
                    dimPart = tok;
                } else if (/^\d+([.,]\d+)?$/.test(tok)) {
                    sizePart = tok;
                    if (i + 1 < tokens.length && /^(b|kib|mib|gib|kb|mb|gb)$/i.test(tokens[i + 1])) {
                        sizePart += " " + tokens[i + 1];
                        i++;
                    }
                } else if (/^\d+([.,]\d+)?(b|kib|mib|gib|kb|mb|gb)$/i.test(tok)) {
                    sizePart = tok;
                }
            }
            const metaParts = [];
            if (fmtPart.length > 0)
                metaParts.push(fmtPart);
            if (dimPart.length > 0)
                metaParts.push(dimPart);
            if (sizePart.length > 0)
                metaParts.push(sizePart);
            title = isImage ? "Görsel" : "İkili veri";
            subtitle = metaParts.join(" • ");
            display = subtitle.length > 0 ? (title + " • " + subtitle) : title;
        } else if (display.length === 0) {
            title = "(Boş metin)";
            subtitle = "";
            display = title;
        } else {
            const lines = preview.split(/\r?\n/);
            const cleanLines = [];
            for (let i = 0; i < lines.length; ++i) {
                const ln = lines[i].replace(/\s+/g, " ").trim();
                if (ln.length > 0)
                    cleanLines.push(ln);
            }
            if (cleanLines.length === 0) {
                title = display;
                subtitle = "";
            } else {
                title = cleanLines[0];
                subtitle = cleanLines.length > 1 ? cleanLines.slice(1).join(" ") : "";
            }
        }

        return {
            id: id,
            raw: raw,
            preview: preview,
            name: title,
            subtitle: subtitle,
            display: display,
            kind: "Pano",
            isImage: isImage,
            isRaster: isRaster,
            isBinary: isBinary,
            ext: ext,
            searchText: root.foldTurkish(display + " " + preview)
        };
    }

    function applyFilter(): void {
        const q = root.foldTurkish(root.query.trim());
        if (q.length === 0) {
            root.filteredEntries = root.allEntries.slice();
            return;
        }
        const out = [];
        for (let i = 0; i < root.allEntries.length; ++i) {
            const item = root.allEntries[i];
            if (item.searchText.indexOf(q) !== -1)
                out.push(item);
        }
        root.filteredEntries = out;
    }

    function loadClipboard(): void {
        root._closed = false;
        if (listProc.running) {
            root._pendingReload = true;
            return;
        }
        root._sawExit = false;
        root._pendingReload = false;
        root.loading = true;
        listProc.running = true;
    }

    function restoreEntry(entry: var): bool {
        if (!entry || !/^\d+$/.test(entry.id))
            return false;
        Quickshell.execDetached([
            "sh",
            "-c",
            "cliphist decode \"$1\" | wl-copy",
            "sh",
            entry.id
        ]);
        return true;
    }

    function deleteEntry(entry: var): void {
        if (!entry || !entry.raw)
            return;

        const nextAll = [];
        for (let i = 0; i < root.allEntries.length; ++i) {
            if (root.allEntries[i].raw !== entry.raw)
                nextAll.push(root.allEntries[i]);
        }
        root.allEntries = nextAll;
        root.applyFilter();

        root._deleteQueue.push(entry.raw);
        root._processNextDelete();
    }

    function _processNextDelete(): void {
        if (deleteProc.running || root._deleteQueue.length === 0)
            return;
        root._activeDeleteLine = root._deleteQueue.shift();
        deleteProc.stdinEnabled = true;
        deleteProc.running = true;
    }

    function requestThumb(entry: var): void {
        if (root._closed || !entry || !entry.isRaster)
            return;
        const id = entry.id;
        if (!/^\d+$/.test(id))
            return;
        if (root.thumbPaths[id] || root._thumbPending[id])
            return;
        const safeExts = {
            png: "png",
            jpg: "jpg",
            jpeg: "jpeg",
            webp: "webp",
            gif: "gif",
            bmp: "bmp",
            tiff: "tiff",
            avif: "avif",
            ico: "ico"
        };
        const ext = safeExts[entry.ext] ?? "img";
        root._thumbPending[id] = true;
        root._thumbQueue.push({ id: id, ext: ext });
        root._processNextThumb();
    }

    function _processNextThumb(): void {
        if (root._closed || thumbProc.running || root._thumbQueue.length === 0)
            return;
        const next = root._thumbQueue.shift();
        root._activeThumbId = next.id;
        root._activeThumbExt = next.ext;
        root._createdThumbs = true;
        thumbProc.command = [
            "sh",
            "-c",
            "mkdir -p -m 700 -- \"$1\" && cliphist decode \"$2\" > \"$1/$2.$3\"",
            "sh",
            root.thumbDir,
            next.id,
            next.ext
        ];
        thumbProc.running = true;
    }

    function cleanupThumbs(): void {
        root._thumbQueue = [];
        root._thumbPending = ({});
        root._activeThumbId = "";
        root._activeThumbExt = "";
        root.thumbPaths = ({});
        if (root._createdThumbs && root.thumbDir.length > 0 && root.thumbDir.endsWith("/kabuk-clipthumbs")) {
            root._createdThumbs = false;
            Quickshell.execDetached(["rm", "-rf", "--", root.thumbDir]);
        }
    }

    function stopAll(): void {
        root._closed = true;
        root._pendingReload = false;
        if (listProc.running)
            listProc.running = false;
        if (thumbProc.running)
            thumbProc.running = false;
        root.loading = false;
        root.cleanupThumbs();
    }

    onQueryChanged: root.applyFilter()

    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            id: listOut
            waitForEnd: true
        }

        onExited: (exitCode, _exitStatus) => {
            root._sawExit = true;
            root.loading = false;
            if (root._closed)
                return;
            if (exitCode !== 0) {
                root.unavailable = true;
                root.allEntries = [];
                root.applyFilter();
            } else {
                root.unavailable = false;
                const lines = listOut.text.split("\n");
                const parsed = [];
                for (let i = 0; i < lines.length; ++i) {
                    const line = lines[i];
                    if (line.length === 0)
                        continue;
                    const item = root.parseLine(line);
                    if (item)
                        parsed.push(item);
                }
                root.allEntries = parsed;
                root.applyFilter();
            }
            if (root._pendingReload && !root._closed)
                root.loadClipboard();
        }

        onRunningChanged: {
            if (!listProc.running && !root._sawExit) {
                root.loading = false;
                if (!root._closed) {
                    root.unavailable = true;
                    root.allEntries = [];
                    root.applyFilter();
                }
            }
        }
    }

    Process {
        id: deleteProc
        command: ["cliphist", "delete"]
        stdinEnabled: true

        onStarted: {
            if (root._activeDeleteLine.length > 0) {
                deleteProc.write(root._activeDeleteLine + "\n");
                root._activeDeleteLine = "";
                deleteProc.stdinEnabled = false;
            }
        }

        onRunningChanged: {
            if (!deleteProc.running) {
                root._activeDeleteLine = "";
                root._processNextDelete();
            }
        }
    }

    Process {
        id: thumbProc

        onExited: (exitCode, _exitStatus) => {
            const doneId = root._activeThumbId;
            const doneExt = root._activeThumbExt;
            root._activeThumbId = "";
            root._activeThumbExt = "";
            if (!root._closed && exitCode === 0 && doneId.length > 0) {
                const next = Object.assign({}, root.thumbPaths);
                next[doneId] = "file://" + root.thumbDir + "/" + doneId + "." + doneExt;
                root.thumbPaths = next;
            }
            if (!root._closed)
                root._processNextThumb();
        }

        onRunningChanged: {
            if (!thumbProc.running && root._activeThumbId.length > 0) {
                root._activeThumbId = "";
                root._activeThumbExt = "";
                if (!root._closed)
                    root._processNextThumb();
            }
        }
    }
}
