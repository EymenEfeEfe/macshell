#!/usr/bin/env python3
"""Tests duz with a made up mouse: dene_aygit.py PROGRAM

The mouse calls itself a gamepad (its buttons are those of one). So the compositor leaves it and its copy alone, the
real pointer never moves, and udev lets the user read it without the rule of bin/fare-izin.
"""
import fcntl, glob, os, select, signal, struct, subprocess, sys, tempfile, time

EV = struct.Struct("llHHi")
SYN, KEY, REL, ABS, MSC = 0, 1, 2, 3, 4
RX, RY, WHEEL, HIRES = 0, 1, 8, 11
SOUTH, EAST = 0x130, 0x131
ID = (3, 0x1209, 0x00D0, 1)
failed = 0


def check(what, ok, got=""):
    global failed
    failed += not ok
    print("ok   " if ok else "FAIL ", what, got)


def ior(n, size):
    return 0x80000000 | size << 16 | ord("E") << 8 | n


class Fake:
    def __init__(self):
        self.fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
        for ev in (KEY, REL, ABS, MSC):
            fcntl.ioctl(self.fd, 0x40045564, ev)
        for b in (SOUTH, EAST, 0x133, 0x134, 0x136, 0x137):
            fcntl.ioctl(self.fd, 0x40045565, b)
        for r in (RX, RY, WHEEL, HIRES):
            fcntl.ioctl(self.fd, 0x40045566, r)
        fcntl.ioctl(self.fd, 0x40045568, 4)
        for a in (0, 1):
            fcntl.ioctl(self.fd, 0x401C5504, struct.pack("Hxx6i", a, 0, -100, 100, 0, 0, 0))
        fcntl.ioctl(self.fd, 0x405C5503, struct.pack("4H80sI", *ID, b"Deneme", 0))
        fcntl.ioctl(self.fd, 0x5501)

    def send(self, *events):
        os.write(self.fd, b"".join(EV.pack(0, 0, *e) for e in (*events, (SYN, 0, 0))))

    def close(self):
        os.close(self.fd)


def find(name, wait=3.0):
    end = time.monotonic() + wait
    while time.monotonic() < end:
        for d in glob.glob("/sys/class/input/event*"):
            try:
                if open(d + "/device/name").read().strip() == name:
                    node = "/dev/input/" + os.path.basename(d)
                    if os.access(node, os.R_OK):
                        return node
            except OSError:
                pass
        time.sleep(0.02)


def read(fd, quiet=0.15):
    out = early.pop(fd, [])
    while select.select([fd], [], [], quiet)[0]:
        try:
            data = os.read(fd, EV.size * 64)
        except OSError:
            break
        out += [EV.unpack_from(data, i)[2:] for i in range(0, len(data), EV.size)]
    return out


early = {}


def drain(*fds):
    """In between, or the queue of 64 events runs over."""
    for fd in fds:
        early[fd] = read(fd, 0)


def total(events, code):
    return sum(v for t, c, v in events if t == REL and c == code)


def ready(log):
    """Waits until the program has taken the mouse."""
    end = time.monotonic() + 3
    while time.monotonic() < end:
        if b"taken" in open(log, "rb").read():
            return True
        time.sleep(0.02)


def nearly_flat(fake, *fds, n=300):
    for i in range(n):
        step = [(REL, RX, 3)]
        if i % 6 == 0:
            step.append((REL, RY, 1))
        fake.send(*step)
        time.sleep(0.001)
        drain(*fds)


program = sys.argv[1]
holder = tempfile.TemporaryDirectory(prefix="kabuk-duz-")
tmp = holder.name
file, log = tmp + "/duz", tmp + "/log"


def write(text):
    with open(file + ".yeni", "w") as f:
        f.write(text)
    os.replace(file + ".yeni", file)


fake = Fake()
run = None
try:
    node = find("Deneme")
    props = subprocess.run(["udevadm", "info", "-q", "property", node or "/dev/null"], capture_output=True, text=True).stdout
    if not node or "ID_INPUT_JOYSTICK=1" not in props or "ID_INPUT_MOUSE" in props:
        sys.exit("the made up mouse is not taken for a gamepad, stopping here:\n" + props)
    direct = os.open(node, os.O_RDONLY | os.O_NONBLOCK)

    run = subprocess.Popen([program, file], env={"KABUK_DUZ_DENEME": "1209:00d0"}, stderr=open(log, "wb"))
    time.sleep(0.4)
    check("no file: no second mouse", find("Deneme (duz)", 0.3) is None)
    fake.send((REL, RX, 5))
    check("and the mouse works as always", total(read(direct), RX) == 5)

    fake.send((KEY, SOUTH, 1))
    write("8\n")
    copy = find("Deneme (duz)")
    check("turned on: there is a second mouse", bool(copy))
    out = os.open(copy, os.O_RDONLY | os.O_NONBLOCK)
    time.sleep(0.8)
    check("not taken while a button is down", b"taken" not in open(log, "rb").read())
    fake.send((KEY, SOUTH, 0))
    check("taken once it is up", bool(ready(log)))
    check("nothing arrives twice", read(out) == [], "")
    read(direct)

    nearly_flat(fake, out, direct)
    got = read(out)
    check("nearly flat: flat", total(got, RX) == 900 and total(got, RY) <= 1, (total(got, RX), total(got, RY)))
    check("the real one is silent", read(direct) == [])

    for _ in range(200):
        fake.send((REL, RX, 2), (REL, RY, -1))
        time.sleep(0.001)
        drain(out)
    got = read(out)
    # the counts across that belonged to the flat stroke before may be missing
    check("27 degrees: untouched", total(got, RX) == 400 and abs(total(got, RY) + 200) <= 6, (total(got, RX), total(got, RY)))

    fake.send((KEY, EAST, 1), (MSC, 4, 0x90002))
    fake.send((REL, WHEEL, -1), (REL, HIRES, -120))
    fake.send((KEY, EAST, 0))
    got = [e for e in read(out) if e[0] != SYN]
    want = [(KEY, EAST, 1), (MSC, 4, 0x90002), (REL, WHEEL, -1), (REL, HIRES, -120), (KEY, EAST, 0)]
    check("buttons and wheel pass", sorted(got) == sorted(want), got if sorted(got) != sorted(want) else "")

    # the way through
    slow = []
    for i in range(400):
        t = time.perf_counter_ns()
        fake.send((REL, RX, 1))
        select.select([out], [], [], 1)
        slow.append((time.perf_counter_ns() - t) / 1000)
        os.read(out, EV.size * 64)
        time.sleep(0.001)
    slow.sort()
    check("fast enough", slow[200] < 300, "delay with this script: half under %.0f us, 99%% under %.0f us" % (slow[200], slow[396]))

    # too slow a reader: the program is stopped, the queue runs over
    fake.send((KEY, SOUTH, 1))
    read(out)
    run.send_signal(signal.SIGSTOP)
    fake.send((KEY, SOUTH, 0))
    fake.send((KEY, EAST, 1))
    for _ in range(3000):
        fake.send((REL, RX, 1), (REL, RY, 1))
    run.send_signal(signal.SIGCONT)
    keys = [e[1:] for e in read(out) if e[0] == KEY]
    check("after a jam the buttons are right", sorted(keys) == [(SOUTH, 0), (EAST, 1)], keys)
    fake.send((KEY, EAST, 0))
    read(out)

    write("0\n")
    time.sleep(0.3)
    check("turned off: the second mouse is gone", find("Deneme (duz)", 0.2) is None)
    read(direct)
    nearly_flat(fake, direct, n=60)
    got = read(direct)
    check("and the mouse works as always", (total(got, RX), total(got, RY)) == (180, 10))

    open(log, "wb").close()
    os.close(out)
    write("14")
    find("Deneme (duz)")
    ready(log)
    run.kill()
    run.wait()
    read(direct)
    fake.send((REL, RX, 7))
    check("killed: the mouse is back at once", total(read(direct), RX) == 7)

    run = subprocess.Popen([program, file], env={"KABUK_DUZ_DENEME": "1209:00d0"}, stderr=open(log, "ab"))
    out = os.open(find("Deneme (duz)"), os.O_RDONLY | os.O_NONBLOCK)
    fake.close()
    time.sleep(0.5)
    check("unplugged: the copy goes too", find("Deneme (duz)", 0.2) is None and run.poll() is None)
    open(log, "wb").close()
    fake = Fake()
    os.close(out)
    out = os.open(find("Deneme (duz)"), os.O_RDONLY | os.O_NONBLOCK)
    check("plugged in again: taken again", bool(ready(log)))
    nearly_flat(fake, out, n=100)
    got = read(out)
    check("and straight again", total(got, RX) == 300 and total(got, RY) <= 1, (total(got, RX), total(got, RY)))
    run.terminate()
    check("ends cleanly", run.wait(2) == 0)
finally:
    if run and run.poll() is None:
        run.kill()
    fake.close()
print(f"{failed} failed" if failed else "all passed")
sys.exit(failed != 0)
