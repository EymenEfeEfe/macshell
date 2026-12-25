#!/usr/bin/env bash
# Pencere dugmelerini (hyprbars) kurulu Hyprland surumu icin derler.
#   build.sh               derler
#   build.sh --gerekirse   sadece eldeki baska bir Hyprland surumu icinse; bitince ayarlari yeniler
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
commit=$(hyprctl version | grep -oE '[0-9a-f]{40}' | head -1)
[ -n "$commit" ] || { echo "Hyprland surumu okunamadi"; exit 1; }
auto=; [ "${1:-}" = --gerekirse ] && auto=1
if [ "$auto" ]; then
    [ "$(cat "$here/hyprbars.surum" 2>/dev/null)" = "$commit" ] && exit 0
    echo "Hyprland degismis, pencere dugmeleri yeniden derleniyor"
    for _ in {1..30}; do curl -fsI -m 5 https://github.com >/dev/null && break; sleep 10; done
fi
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git clone -q --filter=blob:none https://github.com/hyprwm/hyprland-plugins "$tmp/p"; cd "$tmp/p"
pin=$(grep -F "$commit" hyprpm.toml | grep -oE '[0-9a-f]{40}' | tail -1 || true)
if [ -n "$pin" ]; then git checkout -q "$pin"; else echo "Bu surum icin sabitlenmis eklenti yok, en yenisi deneniyor"; fi
nice -n 15 make -C hyprbars all >"$tmp/log" 2>&1 || { tail -5 "$tmp/log"; echo "Derlenemedi, dugmeler simdilik yok"; exit 1; }
install -m755 hyprbars/hyprbars.so "$here/hyprbars.so"
echo "$commit" > "$here/hyprbars.surum"
echo "Dugmeler hazir"
if [ "$auto" ]; then hyprctl reload; fi
