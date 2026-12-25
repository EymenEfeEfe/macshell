# kabuk

macOS Tahoe tarzinda kendi masaustu shell'imiz (Quickshell + Hyprland 0.57).

## Yeni bilgisayara kurma
1. `quickshell-git`, `hyprland`, `hyprlock`, Inter, Material Symbols Rounded ve CaskaydiaCove Nerd Font kurulu olsun.
2. Bu klasoru `~/src/kabuk` olarak koy.
3. `ayarlar/hypr/` icindekileri `~/.config/hypr/` altina kopyala.
4. `hypr/build.sh` calistir (pencere dugmeleri), sonra oturumu kapatip ac.

## Komutlar
- `bin/kilitle`: ekrani kilitler (Super+L)
- `bin/kilit-geri-al`: eski caelestia kilidine doner, `bin/kilit-geri-al yeni` geri gelir
- `bin/duvar RESIM`: duvar kagidini degistirir
- `bin/claude-ac`: Claude uygulamasini acar (Dock ve Spotlight da bunu kullanir); `bin/claude-kur` menuye ekler, `kaldir` ile cikarir
- `bin/firefox-safari`: Firefox'a Safari gorunumu verir, `kaldir` ile geri alir
- `bin/yedekle`: son hali kaydeder, GitHub bagliysa yollar
- `hypr/build.sh`: pencere dugmelerini derler; Hyprland guncellenince acilista kendi calisir

Kod kurallari: AGENTS.md
