#!/usr/bin/env bash
# Kabuk ve kilit programi. Kabuk beklenmedik sekilde kapanirsa yeniden acilir; durdurmak icin:
# qs kill -p ~/src/kabuk
# ~/.config/kabuk/kilit icinde "caelestia" yaziyorsa eski kilit kullanilir (bin/kilit-geri-al).
dir=$(dirname "$(realpath "$0")")
old_lock=$([ "$(cat "$HOME/.config/kabuk/kilit" 2>/dev/null)" = caelestia ] && echo 1)

# Sadece eski kilitte: kabuk kapaninca bildirimler caelestia'ya gecer ve o kapanana kadar geri
# gelmez. Kilitliyken caelestia'ya dokunulmaz, yoksa ekran kilitli kalir.
take_back_notifications() {
    sleep 2
    busctl --user status org.freedesktop.Notifications 2>/dev/null | grep -q "^CommandLine=.*$dir" && return
    while [ "$(timeout 2 caelestia shell lock isLocked 2>/dev/null)" = true ]; do sleep 5; done
    [ "$(timeout 2 caelestia shell lock isLocked 2>/dev/null)" = false ] || return
    caelestia shell -k
    sleep 1
    caelestia shell -d
}

keep_running() {
    local quick=0 began code
    while :; do
        began=$SECONDS
        qs -n -p "$dir"
        code=$?
        # 0: kapatildi ya da zaten acikti. 130 ve 143: elle durduruldu.
        case $code in 0 | 130 | 143) return ;; esac
        hyprctl version || return # oturum bitti
        if ((SECONDS - began < 10)); then quick=$((quick + 1)); else quick=0; fi
        logger -t kabuk "beklenmedik cikis (kod $code), ust uste hizli: $quick"
        ((quick < 3)) || return
        sleep 0.5
        [ "$old_lock" ] && take_back_notifications &
    done
}

# Hyprland guncellendiyse pencere dugmelerini arka planda yeniden derle
"$dir/hypr/build.sh" --gerekirse 2>&1 | logger -t kabuk &

keep_running >/dev/null 2>&1 &
if [ "$old_lock" ]; then
    # Bildirimleri kabuk alsin diye en fazla 1.5 sn beklenir
    for _ in {1..15}; do
        busctl --user status org.freedesktop.Notifications >/dev/null 2>&1 && break
        sleep 0.1
    done
    exec caelestia shell -d
fi
exec "$dir/bin/kilit-nobet" >/dev/null 2>&1
