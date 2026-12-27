// Tests suzgec.h with drawn strokes: cc -O2 -o /tmp/dene dene.c -lm && /tmp/dene
#include <stdio.h>
#include <stdlib.h>
#include "suzgec.h"

static int failed;
static void check(const char *what, int ok, double got)
{
    printf("%s  %s (%.1f)\n", ok ? "ok  " : "FAIL", what, got);
    failed += !ok;
}

struct pen {
    struct suzgec s;
    uint64_t t;
    double x, y;          // where the hand is
    int inx, iny, ox, oy; // counts so far, before and after
    int most;             // largest |oy|
    int jump;             // largest single step across that was not in the input
};

static void to(struct pen *p, double x, double y, int us)
{
    p->t += us;
    p->x = x;
    p->y = y;
    int dx = (int)lround(x) - p->inx, dy = (int)lround(y) - p->iny;
    if (!dx && !dy)
        return; // a mouse is silent then
    p->inx += dx;
    p->iny += dy;
    int rx = dx, ry = dy;
    suzgec_step(&p->s, p->t, &dx, &dy);
    p->ox += dx;
    p->oy += dy;
    if (abs(p->oy) > p->most) p->most = abs(p->oy);
    if (abs(dy - ry) > p->jump) p->jump = abs(dy - ry);
    if (abs(dx - rx) > p->jump) p->jump = abs(dx - rx);
}

// length in counts, the hand speeds up and slows down; bend: how much the direction turns on the way
static void stroke(struct pen *p, double degrees, double length, int ms, double bend, int hz)
{
    int n = ms * hz / 1000;
    double x = p->x, y = p->y;
    for (int i = 0; i < n; i++) {
        double u = (i + 0.5) / n, v = length / n * (1 - cos(2 * M_PI * u));
        double a = (degrees + bend * (u - 0.5)) * M_PI / 180;
        x += v * cos(a);
        y += v * sin(a);
        to(p, x, y, 1000000 / hz);
    }
}

static struct pen pen(double degrees)
{
    struct pen p = { .t = 1000000 };
    suzgec_angle(&p.s, degrees);
    return p;
}

int main(void)
{
    static const int rates[] = { 125, 250, 500, 1000 };
    for (int i = 0; i < 4; i++) {
        printf("%d Hz\n", rates[i]);
        struct pen p = pen(8);
        stroke(&p, 4, 800, 250, 6, rates[i]);
        check("4 degrees and bent: a straight line", p.most <= 2, p.most);
        check("  and as long as before", p.ox == p.inx, p.ox - p.inx);
        p = pen(8);
        stroke(&p, 176, 800, 250, 6, rates[i]);
        check("the same to the left", p.most <= 2 && p.ox == p.inx, p.most);
        p = pen(8);
        stroke(&p, 86, 800, 250, 6, rates[i]);
        check("the same upwards", abs(p.ox) <= 2 && p.oy == p.iny, p.ox);
        p = pen(8);
        stroke(&p, 3, 60, 900, 0, rates[i]);
        check("slow and short", p.most <= 2, p.most);
        p = pen(8);
        stroke(&p, 3, 4000, 300, 6, rates[i]);
        check("fast, high dpi", p.most <= 8, p.most);
        for (int a = 20; a <= 70; a += 10) {
            p = pen(8);
            stroke(&p, a, 800, 250, 0, rates[i]);
            char what[40];
            snprintf(what, sizeof what, "%d degrees: untouched", a);
            check(what, p.ox == p.inx && p.oy == p.iny, hypot(p.ox - p.inx, p.oy - p.iny));
        }
        // a flick, then at once a small correction across
        p = pen(8);
        stroke(&p, 2, 800, 150, 0, rates[i]);
        int before = p.iny, got = p.oy;
        stroke(&p, 90, 20, 80, 0, rates[i]);
        check("correction of 20 after a flick arrives", abs((p.oy - got) - (p.iny - before)) <= 3, (p.oy - got) - (p.iny - before));
        p = pen(8);
        stroke(&p, 2, 800, 150, 0, rates[i]);
        got = p.oy;
        before = p.iny;
        stroke(&p, 90, 6, 60, 0, rates[i]);
        // With 8 ms between reports there is too little to tell it from the end of the flick (0.2 mm at 800 dpi).
        if (rates[i] > 125)
            check("even one of 6", abs((p.oy - got) - (p.iny - before)) <= 3, (p.oy - got) - (p.iny - before));
        // around a circle: nothing may jump
        p = pen(8);
        int n = rates[i];
        for (int k = 0; k <= n; k++)
            to(&p, 300 * sin(2 * M_PI * k / n), 300 - 300 * cos(2 * M_PI * k / n), 1000000 / rates[i]);
        check("circle: no jump", p.jump <= 10 * 1000 / rates[i], p.jump);
        check("circle: ends near its start", hypot(p.ox, p.oy) < 40, hypot(p.ox, p.oy));
    }
    // single counts, as when aiming slowly: nothing is lost
    struct pen p = pen(8);
    for (int i = 0; i < 5; i++) {
        to(&p, p.x, p.y + 1, 200000);
        to(&p, p.x + 1, p.y, 200000);
    }
    check("single slow counts are kept", p.ox == 5 && p.oy == 5, p.ox + p.oy);
    printf(failed ? "%d failed\n" : "all passed\n", failed);
    return failed != 0;
}
