#!/usr/bin/env bash
# Otomatik giristen sonra ekrani kilitler: secili kilit -> olmazsa hyprlock -> o da olmazsa oturumu kapatir.
log() { logger -t boot-lock "$*"; }
svc=$(loginctl show-session "$XDG_SESSION_ID" -p Service --value 2>/dev/null)
# Sifre sddm'de zaten girildiyse ikinci kez sorma. Emin degilsek kilitle.
[ "$svc" = sddm ] && { log "elle giris, kilit atlandi"; exit 0; }

# kilitle, kilit programini en fazla bu kadar saniye bekler, sonra kendisi hyprlock acar
KILIT_BEKLE=${BOOT_LOCK_WAIT:-7} "$HOME/src/kabuk/bin/kilitle" && { log "kilitlendi"; exit 0; }
log "kilitle basarisiz, hyprlock deneniyor"
hyprlock && { log "hyprlock acildi"; exit 0; }
log "hyprlock basarisiz, oturum kapatiliyor"
loginctl terminate-session "$XDG_SESSION_ID"
