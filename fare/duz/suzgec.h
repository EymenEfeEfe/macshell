// Angle snapping: motion that is nearly horizontal or vertical becomes exactly that.
//
// One report of a mouse is a step of 0, 1 or 2 counts and has no useful direction. The direction is taken from
// the path of the last moments: the last 25 ms, and never less than 16 counts. It follows the hand quickly when
// that slows down, so a small correction after a fast flick gets through.
#ifndef SUZGEC_H
#define SUZGEC_H
#include <math.h>
#include <stdint.h>

#define WINDOW_US 25000.0
#define PATH_MIN 16.0  // counts
#define SURE 6.0       // counts before a direction is believed
#define PAUSE_US 80000 // after this a new movement starts

struct suzgec {
    double in, out;  // tangent of the angle that snaps, and of the wider one that lets go again
    double x, y;     // the path of the last moments
    double recent;   // its length
    int axis;        // 0 free, 1 horizontal, 2 vertical
    uint64_t last;
};

static inline void suzgec_angle(struct suzgec *s, double degrees)
{
    s->in = tan(degrees * M_PI / 180);
    s->out = tan(degrees * 1.5 * M_PI / 180);
}

static inline void suzgec_step(struct suzgec *s, uint64_t now, int *dx, int *dy)
{
    double gap = now > s->last ? (double)(now - s->last) : 0;
    s->last = now;
    if (gap > PAUSE_US)
        s->x = s->y = s->recent = s->axis = 0;

    s->recent = s->recent * exp(-gap / WINDOW_US) + hypot(*dx, *dy);
    s->x += *dx;
    s->y += *dy;
    double length = hypot(s->x, s->y), most = fmax(PATH_MIN, s->recent);
    if (length > most) {
        s->x *= most / length;
        s->y *= most / length;
    }

    double ax = fabs(s->x), ay = fabs(s->y);
    int was = s->axis;
    if (s->axis == 1 && ay > ax * s->out)
        s->axis = 0;
    else if (s->axis == 2 && ax > ay * s->out)
        s->axis = 0;
    if (!s->axis && fmax(ax, ay) >= SURE)
        s->axis = ay <= ax * s->in ? 1 : ax <= ay * s->in ? 2 : 0;

    // Let go: what was held back in the last moments was meant after all.
    if (was && s->axis != was) {
        if (was == 1)
            *dy = (int)lround(s->y);
        else
            *dx = (int)lround(s->x);
    }
    if (s->axis == 1)
        *dy = 0;
    else if (s->axis == 2)
        *dx = 0;
}
#endif
