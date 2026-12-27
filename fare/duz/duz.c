// Angle snapping for the SteelSeries mouse, which cannot do it itself (SteelSeries' own program computes it too).
//
//   duz FILE     FILE holds the angle in degrees; 0 or no file: hands off. Changes are taken up at once.
//
// Takes the mouse for itself (EVIOCGRAB) and passes everything on through a virtual one, with suzgec.h applied to
// the motion. If this program ends, for whatever reason, the kernel gives the real mouse back.
// fare/kopru.py turns it on and off as the user service kabuk-fare-duz; bin/fare-kur builds it.
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <libgen.h>
#include <linux/input.h>
#include <linux/sched/types.h>
#include <linux/uinput.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <sys/ioctl.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#include "suzgec.h"

#define MARK "kabuk-duz" // the phys of what we make, so that it is never taken for a mouse again
#define MOST 4
#define SETTLE_US 500000 // the compositor needs a moment to pick up the virtual mouse
#define BITS(n) (((n) + 8 * sizeof(long)) / (8 * sizeof(long)))
#define HAS(set, bit) ((set)[(bit) / (8 * sizeof(long))] >> ((bit) % (8 * sizeof(long))) & 1)

struct mouse {
    char node[32]; // eventN, empty: slot is free
    int in, out;
    bool taken, lost;
    uint64_t born;
    unsigned long down[BITS(KEY_MAX)]; // keys the virtual mouse holds
    struct suzgec filter;
};

static struct mouse mice[MOST];
static double angle;
static volatile sig_atomic_t quit;

static void on_quit(int sig) { (void)sig; quit = 1; }

static uint64_t now_us(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000ull + t.tv_nsec / 1000;
}

static bool ours(const struct input_id *id)
{
    const char *test = getenv("KABUK_DUZ_DENEME"); // vendor:product of a made up mouse
    if (test) {
        unsigned v, p;
        return sscanf(test, "%x:%x", &v, &p) == 2 && id->vendor == v && id->product == p;
    }
    return id->vendor == 0x1038 && (id->product == 0x1878 || id->product == 0x187a || id->product == 0x1838 || id->product == 0x183a);
}

// A virtual mouse that can do what the real one can.
static int mirror(int in, const struct input_id *id)
{
    static const struct { int type, max; unsigned long set; } kinds[] = {
        { EV_KEY, KEY_MAX, UI_SET_KEYBIT }, { EV_REL, REL_MAX, UI_SET_RELBIT },
        { EV_ABS, ABS_MAX, UI_SET_ABSBIT }, { EV_MSC, MSC_MAX, UI_SET_MSCBIT },
    };
    int out = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
    if (out < 0)
        return -1;
    for (size_t k = 0; k < sizeof kinds / sizeof *kinds; k++) {
        unsigned long bits[BITS(KEY_MAX)] = { 0 };
        if (ioctl(in, EVIOCGBIT(kinds[k].type, sizeof bits), bits) <= 0)
            continue;
        bool any = false;
        for (int code = 0; code <= kinds[k].max; code++) {
            if (!HAS(bits, code))
                continue;
            if (!any && ioctl(out, UI_SET_EVBIT, kinds[k].type) < 0)
                goto fail;
            any = true;
            if (ioctl(out, kinds[k].set, code) < 0)
                goto fail;
            if (kinds[k].type == EV_ABS) {
                struct uinput_abs_setup abs = { .code = code };
                if (ioctl(in, EVIOCGABS(code), &abs.absinfo) < 0 || ioctl(out, UI_ABS_SETUP, &abs) < 0)
                    goto fail;
            }
        }
    }
    struct uinput_setup setup = { .id = *id };
    char name[UINPUT_MAX_NAME_SIZE - 8] = "Mouse";
    ioctl(in, EVIOCGNAME(sizeof name), name);
    snprintf(setup.name, sizeof setup.name, "%s (duz)", name);
    if (ioctl(out, UI_SET_PHYS, MARK) == 0 && ioctl(out, UI_DEV_SETUP, &setup) == 0 && ioctl(out, UI_DEV_CREATE) == 0)
        return out;
fail:
    close(out);
    return -1;
}

static void drop(struct mouse *m)
{
    if (!m->node[0])
        return;
    fprintf(stderr, "%s: given back\n", m->node);
    close(m->in); // the real mouse first, so that there is always one
    close(m->out);
    memset(m, 0, sizeof *m);
}

static void look(void)
{
    if (angle <= 0) {
        for (int i = 0; i < MOST; i++)
            drop(&mice[i]);
        return;
    }
    DIR *dir = opendir("/dev/input");
    struct dirent *e;
    while (dir && (e = readdir(dir))) {
        struct mouse *slot = NULL;
        bool known = false;
        if (strncmp(e->d_name, "event", 5) || strlen(e->d_name) >= sizeof slot->node)
            continue;
        for (int i = 0; i < MOST; i++) {
            if (!strcmp(mice[i].node, e->d_name))
                known = true;
            else if (!mice[i].node[0] && !slot)
                slot = &mice[i];
        }
        int in = known || !slot ? -1 : openat(dirfd(dir), e->d_name, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (in < 0)
            continue; // no permission yet: IN_ATTRIB tells when there is
        struct input_id id;
        char phys[64] = "";
        unsigned long rel[BITS(REL_MAX)] = { 0 };
        ioctl(in, EVIOCGPHYS(sizeof phys), phys);
        if (ioctl(in, EVIOCGID, &id) == 0 && ours(&id) && strcmp(phys, MARK)
            && ioctl(in, EVIOCGBIT(EV_REL, sizeof rel), rel) > 0 && HAS(rel, REL_X) && HAS(rel, REL_Y)) {
            int out = mirror(in, &id);
            if (out >= 0) {
                memset(slot, 0, sizeof *slot);
                strcpy(slot->node, e->d_name);
                slot->in = in;
                slot->out = out;
                slot->born = now_us();
                suzgec_angle(&slot->filter, angle);
                continue;
            }
            fprintf(stderr, "uinput: %s\n", strerror(errno));
        }
        close(in);
    }
    if (dir)
        closedir(dir);
}

static bool pressed(int in)
{
    unsigned long keys[BITS(KEY_MAX)] = { 0 };
    ioctl(in, EVIOCGKEY(sizeof keys), keys);
    for (size_t i = 0; i < BITS(KEY_MAX); i++)
        if (keys[i])
            return true;
    return false;
}

// Not while a button is down: the compositor would never see it come up again.
static void take(struct mouse *m)
{
    if (pressed(m->in) || ioctl(m->in, EVIOCGRAB, 1) < 0)
        return;
    if (pressed(m->in)) { // went down just now
        ioctl(m->in, EVIOCGRAB, 0);
        return;
    }
    struct input_event old[64];
    while (read(m->in, old, sizeof old) > 0)
        ; // the compositor has had these
    m->taken = true;
    fprintf(stderr, "%s: taken, %g degrees\n", m->node, angle);
}

struct batch { struct input_event e[256]; int n; };

static void put(struct batch *b, int type, int code, int value)
{
    if (b->n < 256)
        b->e[b->n++] = (struct input_event){ .type = type, .code = code, .value = value };
}

// Returns false when the mouse is gone.
static bool pass(struct mouse *m)
{
    static struct input_event got[64];
    // Reports come whole: the kernel wakes readers at SYN_REPORT, and one is far shorter than this buffer.
    static struct batch b;
    static int dx, dy;
    ssize_t size;
    while ((size = read(m->in, got, sizeof got)) > 0) {
        if (!m->taken)
            continue;
        for (size_t i = 0; i < size / sizeof *got; i++) {
            const struct input_event *e = &got[i];
            if (e->type == EV_SYN && e->code == SYN_DROPPED) {
                m->lost = true;
            } else if (m->lost && !(e->type == EV_SYN && e->code == SYN_REPORT)) {
                continue; // the rest of a report that has a hole in it
            } else if (e->type == EV_SYN && e->code == SYN_REPORT) {
                if (m->lost) { // we were too slow: only what is held down matters now
                    unsigned long keys[BITS(KEY_MAX)] = { 0 };
                    ioctl(m->in, EVIOCGKEY(sizeof keys), keys);
                    b.n = dx = dy = 0;
                    for (int k = 0; k <= KEY_MAX; k++)
                        if (HAS(keys, k) != HAS(m->down, k))
                            put(&b, EV_KEY, k, HAS(keys, k));
                    m->lost = false;
                }
                if (dx || dy)
                    suzgec_step(&m->filter, e->input_event_sec * 1000000ull + e->input_event_usec, &dx, &dy);
                if (dx)
                    put(&b, EV_REL, REL_X, dx);
                if (dy)
                    put(&b, EV_REL, REL_Y, dy);
                for (int k = 0; k < b.n; k++)
                    if (b.e[k].type == EV_KEY) {
                        unsigned long bit = 1ul << b.e[k].code % (8 * sizeof(long)), *word = &m->down[b.e[k].code / (8 * sizeof(long))];
                        *word = b.e[k].value ? *word | bit : *word & ~bit;
                    }
                if (b.n) {
                    put(&b, EV_SYN, SYN_REPORT, 0);
                    if (write(m->out, b.e, b.n * sizeof *b.e) < 0)
                        fprintf(stderr, "uinput: %s\n", strerror(errno));
                }
                b.n = dx = dy = 0;
            } else if (e->type == EV_REL && e->code == REL_X) {
                dx += e->value;
            } else if (e->type == EV_REL && e->code == REL_Y) {
                dy += e->value;
            } else {
                put(&b, e->type, e->code, e->value);
            }
        }
    }
    return size < 0 && (errno == EAGAIN || errno == EINTR);
}

static void read_angle(const char *file)
{
    double degrees = 0;
    FILE *f = fopen(file, "re");
    if (f) {
        if (fscanf(f, "%lf", &degrees) != 1 || !(degrees > 0 && degrees <= 20))
            degrees = 0;
        fclose(f);
    }
    angle = degrees;
    for (int i = 0; i < MOST; i++)
        if (mice[i].node[0] && angle > 0)
            suzgec_angle(&mice[i].filter, angle);
}

int main(int argc, char **argv)
{
    if (argc != 2)
        return fprintf(stderr, "duz FILE\n"), 2;
    // Wake up soon even when a game uses every core: ask for short turns.
    struct sched_attr attr = { .size = sizeof attr, .sched_nice = 0, .sched_runtime = 100000 };
    syscall(SYS_sched_setattr, 0, &attr, 0);
    struct sigaction act = { .sa_handler = on_quit };
    sigaction(SIGTERM, &act, NULL);
    sigaction(SIGINT, &act, NULL);

    char *copy = strdup(argv[1]), *copy2 = strdup(argv[1]);
    const char *name = basename(copy2);
    int bell = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
    int nodes = inotify_add_watch(bell, "/dev/input", IN_CREATE | IN_ATTRIB);
    int files = inotify_add_watch(bell, dirname(copy), IN_CLOSE_WRITE | IN_MOVED_TO | IN_DELETE);
    if (nodes < 0 || files < 0)
        return perror("inotify"), 1;
    read_angle(argv[1]);
    look();

    while (!quit) {
        struct pollfd p[MOST + 1] = { { .fd = bell, .events = POLLIN } };
        int wait = -1;
        for (int i = 0; i < MOST; i++) {
            bool there = mice[i].node[0];
            p[i + 1] = (struct pollfd){ .fd = there ? mice[i].in : -1, .events = POLLIN };
            if (there && !mice[i].taken)
                wait = 50;
        }
        if (poll(p, MOST + 1, wait) < 0 && errno != EINTR)
            return perror("poll"), 1;
        for (int i = 0; i < MOST; i++) {
            struct mouse *m = &mice[i];
            if (m->node[0] && p[i + 1].revents && !pass(m))
                drop(m);
            if (m->node[0] && !m->taken && now_us() - m->born > SETTLE_US)
                take(m);
        }
        if (p[0].revents) {
            char buffer[4096] __attribute__((aligned(8)));
            ssize_t size;
            bool again = false;
            while ((size = read(bell, buffer, sizeof buffer)) > 0)
                for (char *at = buffer; at < buffer + size;) {
                    struct inotify_event *e = (void *)at;
                    if (e->wd == nodes && e->len && !strncmp(e->name, "event", 5))
                        again = true;
                    if (e->wd == files && e->len && !strcmp(e->name, name))
                        read_angle(argv[1]), again = true;
                    at += sizeof *e + e->len;
                }
            if (again)
                look();
        }
    }
    angle = 0;
    look();
    return 0;
}
