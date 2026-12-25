pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    readonly property int maxCount: 50
    readonly property int defaultTimeoutMs: 5000

    property Notification current: null
    property var list: []
    property bool dnd: false
    property bool paused: false

    property int _remainingMs: 5000
    property double _startedAt: 0
    property var _closedHandlers: ({})

    function _timeoutMsFor(n: Notification): int {
        if (!n || n.urgency === NotificationUrgency.Critical)
            return 0;
        if (n.expireTimeout > 0)
            return Math.round(n.expireTimeout * 1000);
        return root.defaultTimeoutMs;
    }

    function _startTimer(ms: int): void {
        expireTimer.stop();
        if (ms <= 0) {
            root._remainingMs = 0;
            return;
        }
        root._remainingMs = ms;
        if (!root.paused) {
            root._startedAt = Date.now();
            expireTimer.interval = ms;
            expireTimer.restart();
        }
    }

    function _connectClosed(n: Notification): void {
        if (!n || root._closedHandlers[n.id])
            return;
        const fn = function(_reason) {
            root._handleClosed(n);
        };
        root._closedHandlers[n.id] = fn;
        n.closed.connect(fn);
    }

    function _disconnectClosed(n: Notification): void {
        if (!n)
            return;
        const fn = root._closedHandlers[n.id];
        if (!fn)
            return;
        n.closed.disconnect(fn);
        delete root._closedHandlers[n.id];
    }

    function _removeFromList(n: Notification): void {
        const idx = root.list.indexOf(n);
        if (idx === -1)
            return;
        const next = root.list.slice();
        next.splice(idx, 1);
        root.list = next;
    }

    function _handleClosed(n: Notification): void {
        root._disconnectClosed(n);
        root._removeFromList(n);
        if (root.current === n) {
            expireTimer.stop();
            root._remainingMs = 0;
            root.current = null;
            root.paused = false;
        }
    }

    function _releaseIfUntracked(n: Notification): void {
        if (!n)
            return;
        if (root.list.indexOf(n) !== -1)
            return;
        root._disconnectClosed(n);
        n.tracked = false;
    }

    function _expireCurrent(): void {
        const n = root.current;
        if (!n)
            return;
        expireTimer.stop();
        root._remainingMs = 0;
        root.current = null;
        root.paused = false;
        if (root.list.indexOf(n) === -1) {
            root._disconnectClosed(n);
            if (n.transient)
                n.expire();
            else
                n.tracked = false;
        }
    }

    function dismissCurrent(): void {
        const n = root.current;
        if (!n)
            return;
        expireTimer.stop();
        root._remainingMs = 0;
        root.current = null;
        root.paused = false;
        root._removeFromList(n);
        root._disconnectClosed(n);
        n.dismiss();
    }

    function clear(): void {
        expireTimer.stop();
        root._remainingMs = 0;
        const cur = root.current;
        const items = root.list.slice();
        root.current = null;
        root.paused = false;
        root.list = [];

        for (let i = 0; i < items.length; ++i) {
            const n = items[i];
            if (!n)
                continue;
            root._disconnectClosed(n);
            n.dismiss();
        }
        if (cur && items.indexOf(cur) === -1) {
            root._disconnectClosed(cur);
            cur.dismiss();
        }
    }

    onPausedChanged: {
        if (!root.current || root.current.urgency === NotificationUrgency.Critical)
            return;
        if (root.paused) {
            if (expireTimer.running) {
                const elapsed = Date.now() - root._startedAt;
                root._remainingMs = Math.max(100, Math.round(root._remainingMs - elapsed));
                expireTimer.stop();
            }
        } else if (root._remainingMs > 0) {
            root._startedAt = Date.now();
            expireTimer.interval = root._remainingMs;
            expireTimer.restart();
        }
    }

    Timer {
        id: expireTimer
        repeat: false
        onTriggered: root._expireCurrent()
    }

    NotificationServer {
        id: server

        keepOnReload: false
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        inlineReplySupported: false

        onNotification: notif => {
            if (!notif)
                return;

            const isCritical = notif.urgency === NotificationUrgency.Critical;
            const isTransient = notif.transient;
            const shouldToast = !root.dnd || isCritical;

            if (isTransient && !shouldToast)
                return;

            notif.tracked = true;
            root._connectClosed(notif);

            if (!isTransient) {
                const next = [notif];
                for (let i = 0; i < root.list.length; ++i) {
                    if (root.list[i] !== notif)
                        next.push(root.list[i]);
                }
                while (next.length > root.maxCount) {
                    const dropped = next.pop();
                    if (dropped && dropped !== root.current) {
                        root._disconnectClosed(dropped);
                        dropped.tracked = false;
                    }
                }
                root.list = next;
            }

            if (shouldToast) {
                const prev = root.current;
                const ms = root._timeoutMsFor(notif);
                expireTimer.stop();
                root._remainingMs = ms;
                root.current = notif;
                if (prev && prev !== notif)
                    root._releaseIfUntracked(prev);
                root._startTimer(ms);
            }
        }
    }
}
