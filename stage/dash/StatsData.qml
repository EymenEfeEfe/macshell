import QtQuick
import Quickshell.Io

Item {
    id: root

    visible: false
    width: 0
    height: 0

    property bool live: false

    property bool cpuReady: false
    property real cpuUsage: 0
    property bool cpuTempAvailable: false
    property int cpuTemp: 0

    property bool memReady: false
    property real memUsage: 0
    property real memUsedGb: 0
    property real memTotalGb: 0

    property bool gpuAvailable: false
    property real gpuUsage: 0
    property bool gpuTempAvailable: false
    property int gpuTemp: 0

    property bool diskReady: false
    property real diskUsage: 0
    property real diskUsedGb: 0
    property real diskTotalGb: 0

    property bool _hasPrevCpu: false
    property double _prevCpuTotal: 0
    property double _prevCpuIdle: 0
    property bool _statLoading: false
    property bool _memLoading: false
    property bool _cpuTempLoading: false

    property bool _hwmonSearched: false
    property bool _hwmonSawExit: false
    property bool _hwmonCancelled: false
    property string _cpuTempPath: ""

    property bool _gpuMissing: false
    property bool _gpuSawExit: false
    property bool _gpuCancelled: false

    property bool _diskFetched: false
    property bool _diskSawExit: false
    property bool _diskCancelled: false

    function _readStat(): void {
        if (!root.live || root._statLoading)
            return;
        root._statLoading = true;
        statFile.reload();
    }

    function _readMeminfo(): void {
        if (!root.live || root._memLoading)
            return;
        root._memLoading = true;
        meminfoFile.reload();
    }

    function _readCpuTemp(): void {
        if (!root.live || root._cpuTempPath.length === 0 || root._cpuTempLoading)
            return;
        root._cpuTempLoading = true;
        cpuTempFile.reload();
    }

    function _findHwmon(): void {
        if (!root.live || root._hwmonSearched || hwmonProc.running)
            return;
        root._hwmonSawExit = false;
        root._hwmonCancelled = false;
        hwmonProc.running = true;
    }

    function _readGpu(): void {
        if (!root.live || root._gpuMissing || gpuProc.running)
            return;
        root._gpuSawExit = false;
        root._gpuCancelled = false;
        gpuProc.running = true;
    }

    function _readDisk(): void {
        if (!root.live || root._diskFetched || diskProc.running)
            return;
        root._diskSawExit = false;
        root._diskCancelled = false;
        diskProc.running = true;
    }

    function _sampleAll(): void {
        if (!root.live)
            return;
        root._readStat();
        root._readMeminfo();
        if (root._cpuTempPath.length > 0)
            root._readCpuTemp();
        else if (!root._hwmonSearched)
            root._findHwmon();
        root._readGpu();
        if (!root._diskFetched)
            root._readDisk();
    }

    function _parseStat(text: string): void {
        root._statLoading = false;
        if (!text)
            return;
        const lines = text.split("\n");
        let cpuLine = "";
        for (let i = 0; i < lines.length; ++i) {
            if (lines[i].startsWith("cpu ")) {
                cpuLine = lines[i];
                break;
            }
        }
        if (cpuLine.length === 0)
            return;
        const parts = cpuLine.trim().split(/\s+/);
        if (parts.length < 5 || parts[0] !== "cpu")
            return;
        const limit = Math.min(9, parts.length);
        let total = 0;
        let idle = 0;
        for (let i = 1; i < limit; ++i) {
            const v = parseFloat(parts[i]);
            if (!isFinite(v))
                return;
            total += v;
            if (i === 4 || i === 5)
                idle += v;
        }
        if (!root._hasPrevCpu) {
            root._prevCpuTotal = total;
            root._prevCpuIdle = idle;
            root._hasPrevCpu = true;
            if (root.live)
                cpuSecondSampleTimer.restart();
            return;
        }
        const deltaTotal = total - root._prevCpuTotal;
        const deltaIdle = idle - root._prevCpuIdle;
        root._prevCpuTotal = total;
        root._prevCpuIdle = idle;
        if (deltaTotal > 0) {
            root.cpuUsage = Math.max(0, Math.min(100, (1 - deltaIdle / deltaTotal) * 100));
            root.cpuReady = true;
        } else if (!root.cpuReady && root.live) {
            cpuSecondSampleTimer.restart();
        }
    }

    function _parseMeminfo(text: string): void {
        root._memLoading = false;
        if (!text)
            return;
        const totalMatch = text.match(/^MemTotal:\s+(\d+)/m);
        const availMatch = text.match(/^MemAvailable:\s+(\d+)/m);
        if (!totalMatch || !availMatch)
            return;
        const totalKiB = parseFloat(totalMatch[1]);
        const availKiB = parseFloat(availMatch[1]);
        if (!isFinite(totalKiB) || !isFinite(availKiB) || totalKiB <= 0)
            return;
        const usedKiB = Math.max(0, totalKiB - availKiB);
        root.memUsage = Math.max(0, Math.min(100, (usedKiB / totalKiB) * 100));
        root.memUsedGb = usedKiB / (1024 * 1024);
        root.memTotalGb = totalKiB / (1024 * 1024);
        root.memReady = true;
    }

    function _parseCpuTemp(text: string): void {
        root._cpuTempLoading = false;
        if (!text)
            return;
        const milli = parseInt(text.trim(), 10);
        if (!isNaN(milli) && milli > -50000 && milli < 200000) {
            root.cpuTemp = Math.round(milli / 1000);
            root.cpuTempAvailable = true;
        }
    }

    function _start(): void {
        root._hasPrevCpu = false;
        root.cpuReady = false;
        root._diskFetched = false;
        root._sampleAll();
    }

    function _stop(): void {
        cpuSecondSampleTimer.stop();
        if (hwmonProc.running) {
            root._hwmonCancelled = true;
            hwmonProc.running = false;
        }
        if (gpuProc.running) {
            root._gpuCancelled = true;
            gpuProc.running = false;
        }
        if (diskProc.running) {
            root._diskCancelled = true;
            diskProc.running = false;
        }
    }

    onLiveChanged: {
        if (root.live)
            root._start();
        else
            root._stop();
    }

    Component.onCompleted: {
        if (root.live)
            root._start();
    }

    Timer {
        id: pollTimer
        interval: 2000
        repeat: true
        running: root.live
        onTriggered: root._sampleAll()
    }

    Timer {
        id: cpuSecondSampleTimer
        interval: 200
        repeat: false
        onTriggered: {
            if (root.live)
                root._readStat();
        }
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        blockLoading: false
        watchChanges: false
        printErrors: false
        onLoaded: root._parseStat(statFile.text())
        onLoadFailed: root._statLoading = false
    }

    FileView {
        id: meminfoFile
        path: "/proc/meminfo"
        blockLoading: false
        watchChanges: false
        printErrors: false
        onLoaded: root._parseMeminfo(meminfoFile.text())
        onLoadFailed: root._memLoading = false
    }

    FileView {
        id: cpuTempFile
        path: root._cpuTempPath
        blockLoading: false
        watchChanges: false
        printErrors: false
        onLoaded: root._parseCpuTemp(cpuTempFile.text())
        onLoadFailed: root._cpuTempLoading = false
    }

    Process {
        id: hwmonProc
        command: [
            "sh",
            "-c",
            "for d in /sys/class/hwmon/hwmon*; do [ -r \"$d/name\" ] || continue; n=$(cat \"$d/name\"); if [ \"$n\" = \"k10temp\" ] || [ \"$n\" = \"coretemp\" ]; then [ -r \"$d/temp1_input\" ] && printf '%s\\n' \"$d/temp1_input\" && exit 0; fi; done; exit 1"
        ]
        stdout: StdioCollector {
            id: hwmonOut
            waitForEnd: true
        }

        onExited: (exitCode, _exitStatus) => {
            root._hwmonSawExit = true;
            if (root._hwmonCancelled)
                return;
            root._hwmonSearched = true;
            if (exitCode !== 0)
                return;
            const found = hwmonOut.text.trim();
            if (found.startsWith("/sys/class/hwmon/") && found.endsWith("/temp1_input")) {
                root._cpuTempPath = found;
                if (root.live)
                    root._readCpuTemp();
            }
        }

        onRunningChanged: {
            if (!hwmonProc.running && !root._hwmonSawExit && !root._hwmonCancelled)
                root._hwmonSearched = true;
        }
    }

    Process {
        id: gpuProc
        command: [
            "nvidia-smi",
            "--query-gpu=utilization.gpu,temperature.gpu",
            "--format=csv,noheader,nounits"
        ]
        stdout: StdioCollector {
            id: gpuOut
            waitForEnd: true
        }

        onExited: (exitCode, _exitStatus) => {
            root._gpuSawExit = true;
            if (root._gpuCancelled)
                return;
            if (exitCode !== 0) {
                root._gpuMissing = true;
                root.gpuAvailable = false;
                root.gpuTempAvailable = false;
                return;
            }
            const lines = gpuOut.text.split("\n");
            let first = "";
            for (let i = 0; i < lines.length; ++i) {
                const ln = lines[i].trim();
                if (ln.length > 0) {
                    first = ln;
                    break;
                }
            }
            if (first.length === 0)
                return;
            const cols = first.split(",");
            const util = cols.length >= 1 ? parseFloat(cols[0].trim()) : NaN;
            const temp = cols.length >= 2 ? parseFloat(cols[1].trim()) : NaN;
            if (isFinite(util)) {
                root.gpuUsage = Math.max(0, Math.min(100, util));
                root.gpuAvailable = true;
            }
            if (isFinite(temp)) {
                root.gpuTemp = Math.round(temp);
                root.gpuTempAvailable = true;
            } else {
                root.gpuTempAvailable = false;
            }
        }

        onRunningChanged: {
            if (!gpuProc.running && !root._gpuSawExit && !root._gpuCancelled) {
                root._gpuMissing = true;
                root.gpuAvailable = false;
                root.gpuTempAvailable = false;
            }
        }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", "--output=used,size", "/"]
        stdout: StdioCollector {
            id: diskOut
            waitForEnd: true
        }

        onExited: (exitCode, _exitStatus) => {
            root._diskSawExit = true;
            if (root._diskCancelled)
                return;
            root._diskFetched = true;
            if (exitCode !== 0)
                return;
            const lines = diskOut.text.split("\n").map(s => s.trim()).filter(s => s.length > 0);
            if (lines.length < 2)
                return;
            const cols = lines[1].split(/\s+/);
            if (cols.length < 2)
                return;
            const used = parseFloat(cols[0]);
            const size = parseFloat(cols[1]);
            if (isFinite(used) && isFinite(size) && size > 0) {
                root.diskUsage = Math.max(0, Math.min(100, (used / size) * 100));
                root.diskUsedGb = used / (1024 * 1024 * 1024);
                root.diskTotalGb = size / (1024 * 1024 * 1024);
                root.diskReady = true;
            }
        }

        onRunningChanged: {
            if (!diskProc.running && !root._diskSawExit && !root._diskCancelled)
                root._diskFetched = true;
        }
    }
}
