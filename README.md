# macshell

Hyprland için macOS Tahoe tarzında masaüstü shell'i. [Quickshell](https://quickshell.org) ile yazıldı.

*A macOS Tahoe style desktop shell for Hyprland, written with Quickshell. The UI is in Turkish. GPL-3.0.*

## Neler var
- Üst çubuk, Apple menüsü, Denetim Merkezi, bildirimler
- Kendini gizleyen Dock, Spotlight, Mission Control, pano geçmişi
- Kırılma efektli Liquid Glass paneller
- Üst ortadan açılan pano (takvim, müzik, sistem)
- Kilit ekranı (ayrı program, shell çökse de kilit durur)
- **Claude**: Claude Code için cam arayüz. Tek başına hali: [claude-glass](https://github.com/EymenEfeEfe/claude-glass)
- **Fare**: SteelSeries Aerox 3 Wireless için DPI, ışık, uyku ve açı düzeltme (angle snapping) ayarları
- Firefox'a Safari görünümü

## Önce oku
- Kendi bilgisayarım için yazdım: Arch Linux, Hyprland 0.57 (Lua ayar dosyası), tek ekran. Başka sürümde düzeltme gerekebilir.
- Hava durumu kartı konumunu IP adresinden bulur (ip-api.com).
- Klasörün yeri **`~/src/kabuk`** olmalı, bazı yollar buna göre yazılı.
- `ayarlar/hypr/` benim kişisel Hyprland ayarım. Üstüne yazmadan önce **kendi ayarını yedekle**.
- `boot-lock.sh` otomatik girişten sonra ekranı kilitler, kilit açılamazsa oturumu kapatır. Otomatik giriş kullanmıyorsan `hyprland.lua` içindeki satırını sil.

## Kurulum
Gerekenler: `quickshell-git`, `hyprland`, `hyprlock`, Qt 6, Python 3, `kitty`
Yazı tipleri: Inter, Material Symbols Rounded, CaskaydiaCove Nerd Font

```bash
git clone https://github.com/EymenEfeEfe/macshell ~/src/kabuk
cd ~/src/kabuk
./start.sh                                     # dene

cp -r ~/.config/hypr ~/.config/hypr.yedek      # kalıcı kurmadan önce yedek
cp -r ayarlar/hypr/. ~/.config/hypr/
hypr/build.sh                                  # pencere düğmeleri, sonra oturumu kapatıp aç
```

Durdurmak için: `qs kill -p ~/src/kabuk`

## Komutlar
| Komut | İş |
|---|---|
| `bin/kilitle` | Ekranı kilitler (Super+L) |
| `bin/duvar RESIM` | Duvar kağıdını değiştirir |
| `bin/claude-ac` | Claude uygulamasını açar. `bin/claude-kur` menüye ekler, `kaldir` ile çıkarır |
| `bin/fare-ac` | Fare uygulamasını açar. `bin/fare-kur` menüye ekler, `kaldir` ile çıkarır |
| `sudo bin/fare-izin` | Açı düzeltme için bir kerelik izin |
| `bin/firefox-safari` | Firefox'a Safari görünümü verir, `kaldir` ile geri alır |
| `bin/yedekle` | Değişiklikleri kaydeder, GitHub bağlıysa oraya da yollar |
| `hypr/build.sh` | Pencere düğmelerini derler. Hyprland güncellenince açılışta kendi çalışır |

Fare uygulaması [rivalcfg](https://github.com/flozz/rivalcfg) ister. Kod kuralları: [AGENTS.md](AGENTS.md)

## Lisans
[GPL-3.0](LICENSE). Başkalarından alınanlar:
- `firefox/chrome/MacTahoe`: [MacTahoe-gtk-theme](https://github.com/vinceliuice/MacTahoe-gtk-theme) (MIT, `firefox/LICENSE-MacTahoe`), [firefox-gnome-theme](https://github.com/rafaelmardojai/firefox-gnome-theme) üstüne kurulu
- `stage/dash/bongocat.gif`: [caelestia shell](https://github.com/caelestia-dots/shell) (GPL-3.0)
- `claude/tablolar`: Raffaello, Veronese ve Bruegel tabloları, kamu malı

Apple, SteelSeries ya da Anthropic ile bağlantısı yoktur. macOS, Safari ve Claude adları sahiplerinindir.
