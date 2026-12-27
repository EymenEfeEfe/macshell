#!/usr/bin/env python3
"""Talks to the mouse for the Fare app, through rivalcfg.

Reads one JSON object per line, {"dpi": {...}} and so on, and answers with JSON lines.
The mouse cannot tell its settings, only its battery, so what was chosen last is kept in a file.
Nothing is written to the mouse until the user has chosen something.
KABUK_FARE_SAHTE=1 works without touching a real mouse; =uyuyor, =yok and =izinsiz play the other cases.

Angle snapping ("duz") is not a setting of the mouse: the program in fare/duz does it, bin/fare-duz starts and stops it.
"""
import glob
import json
import os
import re
import select
import subprocess
import sys
import time

FAKE = os.environ.get("KABUK_FARE_SAHTE")
if FAKE:
    os.environ["RIVALCFG_DRY"] = "1"

try:
    from rivalcfg.mouse import get_mouse
except ImportError:
    sys.exit(3)

VENDOR = 0x1038
# With the cable in, the receiver is usually still there too: the cable comes first.
MODELS = [(0x187A, True), (0x183A, True), (0x1878, False), (0x1838, False)]
RATES = (125, 250, 500, 1000)
DEFAULTS = {
    "dpi": {"liste": [400, 800, 1200, 2400, 3200], "secili": 0},
    "hiz": 1000,
    "isik": {"mod": "gokkusagi", "renkler": ["#ff0000", "#00ff00", "#0000ff"]},
    "uyku": 5,
    "duz": "kapali",
}
ANGLES = {"kapali": 0, "hafif": 4, "orta": 8, "guclu": 14}  # degrees
FILE = os.path.join(
    os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "kabuk-fare", "ayar.json"
)


def say(**what):
    print(json.dumps(what), flush=True)


def clean(name, value):
    """The value in a form that is safe to send, or an exception."""
    if name == "dpi":
        steps = [min(18000, max(100, round(int(d) / 100) * 100)) for d in value["liste"]][:5]
        if not steps:
            raise ValueError("no steps")
        return {"liste": steps, "secili": min(len(steps) - 1, max(0, int(value["secili"])))}
    if name == "hiz":
        if value not in RATES:
            raise ValueError("rate")
        return value
    if name == "uyku":
        return min(20, max(0, int(value)))
    if name == "isik":
        colors = value["renkler"]
        if value["mod"] not in ("kapali", "renk", "gokkusagi") or len(colors) != 3:
            raise ValueError("light")
        if not all(re.fullmatch(r"#[0-9a-f]{6}", c) for c in colors):
            raise ValueError("color")
        return {"mod": value["mod"], "renkler": list(colors)}
    if name == "duz":
        if value not in ANGLES:
            raise ValueError("angle")
        return value
    if name == "sifirla":
        return True
    raise ValueError(name)


def write(mouse, name, value):
    if name == "dpi":
        mouse.set_sensitivity(value["liste"], value["secili"])
        # what the rivalcfg command keeps in its own file
        mouse.mouse_settings.set("sensitivity", ", ".join(map(str, value["liste"])))
    elif name == "hiz":
        mouse.set_polling_rate(value)
    elif name == "uyku":
        mouse.set_sleep_timer(value)
    elif name == "isik":
        # default_lighting is what the mouse shows by itself after waking up. Colors are not kept in it.
        if value["mod"] == "gokkusagi":
            mouse.set_default_lighting("rainbow")
            mouse.set_rainbow_effect()
        else:
            mouse.set_default_lighting("off")
            colors = value["renkler"] if value["mod"] == "renk" else ["#000000"] * 3
            mouse.set_z1_color(colors[0])
            mouse.set_z2_color(colors[1])
            mouse.set_z3_color(colors[2])
    elif name == "sifirla":
        mouse.reset_settings()
    mouse.save()


def may_read():
    """Whether bin/fare-izin has been run, as far as the program in fare/duz is concerned."""
    if FAKE:
        return FAKE != "izinsiz"
    for path in glob.glob("/sys/class/input/event*"):
        try:
            if "/virtual/" in os.path.realpath(path):
                continue
            with open(path + "/device/id/vendor") as v, open(path + "/device/id/product") as p:
                if int(v.read(), 16) != VENDOR or int(p.read(), 16) not in (m[0] for m in MODELS):
                    continue
            with open(path + "/device/capabilities/rel") as r:
                if int(r.read().split()[-1], 16) & 3 != 3:
                    continue
        except OSError:
            continue  # unplugged while looking
        return os.access("/dev/input/" + os.path.basename(path), os.R_OK) and os.access("/dev/uinput", os.W_OK)
    return os.path.exists("/etc/udev/rules.d/71-kabuk-fare.rules")


class Bridge:
    def __init__(self):
        self.chosen = {}
        self.pending = {}
        self.status = None
        self.next_look = 0
        self.straight = None
        try:
            with open(FILE) as f:
                for name, value in json.load(f).items():
                    self.chosen[name] = clean(name, value)
        except FileNotFoundError:
            pass
        except Exception as e:
            print("ayar.json:", e, file=sys.stderr)

    def tell_settings(self):
        # With what is still waiting, or the window would jump back to the old value for a moment.
        chosen = {**self.chosen, **{n: v for n, v in self.pending.items() if n in DEFAULTS}}
        say(ayar={**DEFAULTS, **chosen}, bilinen=sorted(chosen))

    def keep(self):
        os.makedirs(os.path.dirname(FILE), exist_ok=True)
        with open(FILE + ".yeni", "w") as f:
            json.dump(self.chosen, f, indent=1)
        os.replace(FILE + ".yeni", FILE)

    def set_straight(self):
        """Makes it as chosen. Fine to repeat."""
        degrees = ANGLES[self.chosen.get("duz", "kapali")]
        if not FAKE:
            file = os.path.join(os.path.dirname(FILE), "duz")
            if degrees or os.path.exists(file):
                with open(file + ".yeni", "w") as f:
                    f.write(f"{degrees}\n")
                os.replace(file + ".yeni", file)  # the running program sees this
            tool = os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(__file__))), "bin", "fare-duz")
            done = subprocess.run([tool, "ac" if degrees else "kapat"], stdin=subprocess.DEVNULL, stdout=sys.stderr)
            if done.returncode:
                return self.tell_straight("hata")
        self.look_straight()

    def look_straight(self):
        if self.chosen.get("duz", "kapali") == "kapali":
            state = "kapali"
        elif not may_read():
            state = "izin"  # the program waits for it by itself
        elif FAKE or subprocess.run(["systemctl", "--user", "--quiet", "is-active", "kabuk-fare-duz"], stdin=subprocess.DEVNULL).returncode == 0:
            state = "acik"
        else:
            state = "hata"
        self.tell_straight(state)

    def tell_straight(self, state):
        if state != self.straight:
            self.straight = state
            say(duz=state)

    def find(self):
        if FAKE:
            return None if FAKE == "yok" else MODELS[2]
        there = set()
        for path in glob.glob("/sys/bus/usb/devices/*/idProduct"):
            try:
                with open(path) as p, open(path[: -len("idProduct")] + "idVendor") as v:
                    if int(v.read(), 16) == VENDOR:
                        there.add(int(p.read(), 16))
            except OSError:
                pass  # unplugged while looking
        return next((m for m in MODELS if m[0] in there), None)

    def battery(self, mouse):
        if FAKE:
            return {"level": None if FAKE == "uyuyor" else 72, "is_charging": False}
        for _ in range(3):  # one answer gets lost now and then
            result = mouse.battery
            if result["level"] is not None:
                return result
        return result

    def look(self):
        """Finds the mouse, reads the battery and writes what is waiting."""
        found = self.find()
        info = {"durum": "yok", "pil": -1, "sarj": False, "kablo": False, "model": ""}
        if found:
            product, info["kablo"] = found
            info["model"] = "Dragon Lore" if product in (0x1878, 0x187A) else ""
            mouse = None
            try:
                mouse = get_mouse(VENDOR, product)
                power = self.battery(mouse)
                info["durum"] = "uyuyor" if power["level"] is None else "hazir"
                if power["level"] is not None:
                    info["pil"], info["sarj"] = power["level"], bool(power["is_charging"])
                    # Colors are gone after the mouse was off.
                    light = self.chosen.get("isik")
                    if self.status != "hazir" and light and light["mod"] != "gokkusagi":
                        self.pending.setdefault("isik", light)
                    self.flush(mouse)
            except (OSError, PermissionError) as e:
                print("mouse:", e, file=sys.stderr)
                info["durum"] = "izin"
            finally:
                if mouse:
                    mouse.close()
        self.status = info["durum"]
        say(**info)
        if self.pending:
            say(bekliyor=sorted(self.pending))
        self.next_look = time.monotonic() + (30 if self.status == "hazir" else 2)

    def flush(self, mouse):
        while self.pending:
            name = next(iter(self.pending))
            value = self.pending[name]
            write(mouse, name, value)  # an OSError leaves it waiting for the next look
            del self.pending[name]
            if name == "sifirla":
                self.chosen = dict(DEFAULTS)
                self.keep()
                self.tell_settings()
                self.set_straight()
            elif self.chosen.get(name) != value:
                self.chosen[name] = value
                self.keep()
            say(yazildi=name)

    def take(self, line):
        try:
            for name, value in json.loads(line).items():
                value = clean(name, value)
                if name == "duz":
                    self.chosen[name] = value
                    self.keep()
                    self.set_straight()
                    continue
                if name == "sifirla":
                    self.pending.clear()
                self.pending.pop(name, None)
                self.pending[name] = value
        except Exception as e:
            say(hata=str(e))

    def run(self):
        self.tell_settings()
        if "duz" in self.chosen:
            self.set_straight()
        rest = b""
        while True:
            wait = max(0, self.next_look - time.monotonic())
            if self.straight == "izin":
                wait = min(wait, 1)
            if select.select([0], [], [], wait)[0]:
                data = os.read(0, 65536)
                if not data:
                    return
                *lines, rest = (rest + data).split(b"\n")
                for line in filter(None, lines):
                    self.take(line)
                if self.pending:
                    self.next_look = 0
            if self.straight == "izin":
                self.look_straight()
            if time.monotonic() >= self.next_look:
                self.look()


if __name__ == "__main__":
    try:
        Bridge().run()
    except (KeyboardInterrupt, BrokenPipeError):
        pass
