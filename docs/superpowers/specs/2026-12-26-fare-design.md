# Fare: SteelSeries faresi icin ayar uygulamasi

**Neden:** SteelSeries GG Linux'ta yok, rivalcfg sadece terminalden calisiyor. Kullanici "cli gibi olmasin, hakiki app" istedi.

**Ne:** Kendi penceresi, ikonu ve fare cizimi olan ayri program (`fare.qml`, sinif `kabuk-fare`), Claude uygulamasi gibi.
DPI (5 adima kadar, secilen adim hemen gecerli), yenileme hizi, isik (kapali / renk / gokkusagi, uc bolge), uyku, pil, fabrika ayarlari.
Kaydet dugmesi yok. Spotlight, Dock ve Apple menusunden acilir.

**Yaklasimlar:** hazir `rivalcfg-gui` (GTK3, uyumsuz gorunum) / Kabuk'un icinde pencere / ayri program. Secilen: ayri program;
kabuk cokse bile etkilenmez, normal uygulama gibi davranir.

**Kisitlar:** Fare ayarlarini geri soylemiyor, sadece pil okunuyor: son secilenler `~/.local/state/kabuk-fare/ayar.json`.
Ozel renkler farede kalici degil: uygulama acikken fare uyaninca yeniden yazilir. Kullanici dokunmadan fareye hicbir sey yazilmaz.

**Yok:** tus atama (yanlis atama sol tiki kaybettirir), makro, arka planda calisan servis.

**Parcalar:** `fare/kopru.py` (rivalcfg ile konusur, satir satir JSON), `fare/Durum.qml` (durum), `fare/Main.qml` (pencere),
`fare/Cizim.qml` (fare), `Kart/Secici/Kaydirici.qml`. `KABUK_FARE_SAHTE=1`: gercek fareye dokunmadan deneme.

## Aci duzeltme (2026-12-27)
Kullanici orijinal programdaki "dumduz kayma" ayarini istedi (angle snapping). Farede boyle bir komut yok, SteelSeries GG de bilgisayarda
hesapliyor. Secilen: fareyi tutup (EVIOCGRAB) duzeltilmis hareketi sanal fareden veren kucuk C programi (`fare/duz`), kapaliyken hic calismaz.
Elenen: libinput Lua eklentisi (her degisiklikte oturum kapatmak gerekir, ayar okuyamaz). Bir kez izin: `bin/fare-izin`.
