import QtQuick
import Quickshell

QtObject {
    id: root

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

    function lowerTurkish(s: string): string {
        if (!s)
            return "";
        return s
            .replace(/İ/g, "i")
            .replace(/I/g, "ı")
            .replace(/Ş/g, "ş")
            .replace(/Ğ/g, "ğ")
            .replace(/Ü/g, "ü")
            .replace(/Ö/g, "ö")
            .replace(/Ç/g, "ç")
            .toLowerCase()
            .replace(/\u0307/g, "");
    }

    function resolveIcon(icon: string): string {
        if (!icon)
            return "";
        if (icon.startsWith("file://") || icon.startsWith("qrc://"))
            return icon;
        if (icon.startsWith("/"))
            return "file://" + icon;
        return Quickshell.iconPath(icon, true);
    }

    // Small recursive-descent arithmetic parser.
    function parseArithmetic(input: string): string {
        const expr = input.trim();
        if (expr.length === 0 || expr.length > 200)
            return "";

        let pos = 0;
        let hasOperator = false;
        let depth = 0;

        function skipWs() {
            while (pos < expr.length && (expr[pos] === " " || expr[pos] === "\t"))
                pos++;
        }

        function parseNumber() {
            skipWs();
            const start = pos;
            let seenDigit = false;
            let seenDot = false;
            while (pos < expr.length) {
                const ch = expr[pos];
                if (ch >= "0" && ch <= "9") {
                    seenDigit = true;
                    pos++;
                } else if (ch === "." && !seenDot) {
                    seenDot = true;
                    pos++;
                } else {
                    break;
                }
            }
            if (!seenDigit)
                return null;
            const value = Number(expr.slice(start, pos));
            return isFinite(value) ? value : null;
        }

        function parsePrimary() {
            skipWs();
            if (pos >= expr.length)
                return null;
            if (expr[pos] === "(") {
                if (depth >= 32)
                    return null;
                depth++;
                pos++;
                const inner = parseExpr();
                skipWs();
                if (inner === null || pos >= expr.length || expr[pos] !== ")")
                    return null;
                pos++;
                depth--;
                return inner;
            }
            return parseNumber();
        }

        function parsePower() {
            const base = parsePrimary();
            if (base === null)
                return null;
            skipWs();
            if (pos < expr.length && expr[pos] === "^") {
                hasOperator = true;
                pos++;
                const exp = parseUnary();
                if (exp === null)
                    return null;
                const val = Math.pow(base, exp);
                return isFinite(val) ? val : null;
            }
            return base;
        }

        function parseUnary() {
            skipWs();
            if (pos < expr.length && (expr[pos] === "+" || expr[pos] === "-")) {
                const op = expr[pos++];
                hasOperator = true;
                const val = parseUnary();
                if (val === null)
                    return null;
                return op === "-" ? -val : val;
            }
            return parsePower();
        }

        function parseTerm() {
            let left = parseUnary();
            if (left === null)
                return null;
            while (true) {
                skipWs();
                if (pos >= expr.length)
                    break;
                const op = expr[pos];
                if (op !== "*" && op !== "/" && op !== "%" && op !== "×" && op !== "÷")
                    break;
                hasOperator = true;
                pos++;
                const right = parseUnary();
                if (right === null)
                    return null;
                if (op === "*" || op === "×") {
                    left = left * right;
                } else if (op === "/" || op === "÷") {
                    if (right === 0)
                        return null;
                    left = left / right;
                } else {
                    if (right === 0)
                        return null;
                    left = left % right;
                }
                if (!isFinite(left))
                    return null;
            }
            return left;
        }

        function parseExpr() {
            let left = parseTerm();
            if (left === null)
                return null;
            while (true) {
                skipWs();
                if (pos >= expr.length)
                    break;
                const op = expr[pos];
                if (op !== "+" && op !== "-")
                    break;
                hasOperator = true;
                pos++;
                const right = parseTerm();
                if (right === null)
                    return null;
                left = op === "+" ? left + right : left - right;
                if (!isFinite(left))
                    return null;
            }
            return left;
        }

        const result = parseExpr();
        skipWs();
        if (result === null || !hasOperator || pos !== expr.length || !isFinite(result))
            return "";

        const rounded = Math.abs(result) < 1e-12 ? 0 : Number(result.toPrecision(12));
        return String(rounded);
    }

    function search(rawInput: string): var {
        const rawQuery = rawInput.trim();
        const qFold = root.foldTurkish(rawQuery);
        const qLower = root.lowerTurkish(rawQuery);

        const entries = DesktopEntries.applications.values;
        const ranked = [];
        let visibleCount = 0;

        for (let i = 0; i < entries.length; ++i) {
            const entry = entries[i];
            if (!entry || entry.noDisplay)
                continue;
            visibleCount++;

            if (qFold.length === 0)
                continue;

            const name = entry.name || "";
            const comment = entry.comment || "";
            const genericName = entry.genericName || "";
            const nameFold = root.foldTurkish(name);
            const nameLower = root.lowerTurkish(name);

            let rank = -1;
            let exact = 1;

            if (nameFold.startsWith(qFold)) {
                rank = 0;
                exact = nameLower.startsWith(qLower) ? 0 : 1;
            } else {
                const words = nameFold.split(/[\s\-_.:/()]+/);
                for (let w = 0; w < words.length; ++w) {
                    if (words[w].length > 0 && words[w].startsWith(qFold)) {
                        rank = 1;
                        const lowerWords = nameLower.split(/[\s\-_.:/()]+/);
                        exact = (w < lowerWords.length && lowerWords[w].startsWith(qLower)) ? 0 : 1;
                        break;
                    }
                }
            }

            if (rank === -1 && nameFold.indexOf(qFold) !== -1) {
                rank = 2;
                exact = nameLower.indexOf(qLower) !== -1 ? 0 : 1;
            }

            if (rank === -1 && genericName.length > 0) {
                const genericFold = root.foldTurkish(genericName);
                if (genericFold.startsWith(qFold)) {
                    rank = 3;
                    exact = root.lowerTurkish(genericName).startsWith(qLower) ? 0 : 1;
                } else if (genericFold.indexOf(qFold) !== -1) {
                    rank = 3.5;
                    exact = root.lowerTurkish(genericName).indexOf(qLower) !== -1 ? 0 : 1;
                }
            }

            if (rank === -1 && entry.keywords && entry.keywords.length > 0) {
                for (let k = 0; k < entry.keywords.length; ++k) {
                    const kw = entry.keywords[k] || "";
                    const kwFold = root.foldTurkish(kw);
                    if (kwFold.startsWith(qFold)) {
                        rank = 4;
                        exact = root.lowerTurkish(kw).startsWith(qLower) ? 0 : 1;
                        break;
                    } else if (kwFold.indexOf(qFold) !== -1) {
                        if (rank === -1 || rank > 4.5) {
                            rank = 4.5;
                            exact = root.lowerTurkish(kw).indexOf(qLower) !== -1 ? 0 : 1;
                        }
                    }
                }
            }

            if (rank !== -1) {
                ranked.push({
                    rank: rank,
                    exact: exact,
                    nameLen: nameFold.length,
                    sortKey: nameFold,
                    isCalc: false,
                    kind: "Uygulama",
                    name: name,
                    subtitle: comment.length > 0 ? comment : genericName,
                    iconPath: root.resolveIcon(entry.icon),
                    entry: entry
                });
            }
        }

        if (qFold.length === 0) {
            return {
                results: [],
                totalApps: visibleCount,
                completion: ""
            };
        }

        ranked.sort(function(a, b) {
            if (a.rank !== b.rank)
                return a.rank - b.rank;
            if (a.exact !== b.exact)
                return a.exact - b.exact;
            if (a.nameLen !== b.nameLen)
                return a.nameLen - b.nameLen;
            return a.sortKey < b.sortKey ? -1 : (a.sortKey > b.sortKey ? 1 : 0);
        });

        const calcResult = root.parseArithmetic(rawQuery);
        if (calcResult.length > 0) {
            ranked.unshift({
                isCalc: true,
                kind: "Hesap",
                name: calcResult,
                subtitle: "Sonucu panoya kopyala",
                iconPath: "",
                entry: null
            });
        }

        let completion = "";
        if (rawInput.length > 0 && !rawInput.startsWith(" ") && ranked.length > 0 && !ranked[0].isCalc) {
            const topName = ranked[0].name;
            const rawFold = root.foldTurkish(rawInput);
            if (topName.length > rawInput.length) {
                const prefixFold = root.foldTurkish(topName.slice(0, rawInput.length));
                if (prefixFold === rawFold)
                    completion = topName.slice(rawInput.length);
            }
        }

        return {
            results: ranked,
            totalApps: visibleCount,
            completion: completion
        };
    }

    function launch(item: var): bool {
        if (!item)
            return false;
        if (item.isCalc) {
            Quickshell.execDetached(["wl-copy", "--", item.name]);
            return true;
        }
        if (item.entry) {
            if (item.entry.runInTerminal) {
                Quickshell.execDetached({
                    command: ["kitty", ...item.entry.command],
                    workingDirectory: item.entry.workingDirectory
                });
            } else {
                item.entry.execute();
            }
            return true;
        }
        return false;
    }
}
