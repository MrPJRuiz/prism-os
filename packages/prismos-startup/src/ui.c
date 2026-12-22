/* The selector uses a 1280x720 artboard. Text, targets and focus are live. */
#include "sm.h"

#include <math.h>
#include <pango/pangocairo.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

static double S = 1.0;
static char assets_dir[256] = "/usr/share/prismos-startup";

void sm_ui_assets(const char *dir)
{
    snprintf(assets_dir, sizeof assets_dir, "%s", dir);
}

static double px(double v)
{
    return v * S;
}

static void rounded(cairo_t *cr, double x, double y, double w, double h, double r)
{
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + w - r, y + r, r, -M_PI / 2, 0);
    cairo_arc(cr, x + w - r, y + h - r, r, 0, M_PI / 2);
    cairo_arc(cr, x + r, y + h - r, r, M_PI / 2, M_PI);
    cairo_arc(cr, x + r, y + r, r, M_PI, 3 * M_PI / 2);
    cairo_close_path(cr);
}

/* A CSS linear-gradient(<deg>) across the box: its line runs through the
 * middle and is long enough for the corners to meet the end colours. */
static cairo_pattern_t *css_linear(double x, double y, double w, double h, double deg)
{
    double a = deg * M_PI / 180.0, dx = sin(a), dy = -cos(a);
    double len = fabs(w * dx) + fabs(h * dy);
    double cx = x + w / 2, cy = y + h / 2;
    return cairo_pattern_create_linear(cx - dx * len / 2, cy - dy * len / 2,
                                       cx + dx * len / 2, cy + dy * len / 2);
}

static void stop(cairo_pattern_t *p, double at, unsigned rgb, double alpha)
{
    cairo_pattern_add_color_stop_rgba(p, at, ((rgb >> 16) & 255) / 255.0,
                                      ((rgb >> 8) & 255) / 255.0, (rgb & 255) / 255.0, alpha);
}

static void accent(cairo_pattern_t *p)
{
    stop(p, 0, 0x8fb4ff, 1);
    stop(p, 0.5, 0x9d8ff0, 1);
    stop(p, 1, 0xf0a3ae, 1);
}

struct text {
    PangoLayout *layout;
    int w, h;
};

static struct text text_make(cairo_t *cr, const char *str, double size, int weight, double spacing_em)
{
    struct text t;
    t.layout = pango_cairo_create_layout(cr);
    /* Letter positions as designed, not snapped to whole pixels: snapping
     * makes small text visibly wider than the artboard's. */
    cairo_font_options_t *options = cairo_font_options_create();
    cairo_font_options_set_hint_metrics(options, CAIRO_HINT_METRICS_OFF);
    cairo_font_options_set_hint_style(options, CAIRO_HINT_STYLE_NONE);
    cairo_font_options_set_antialias(options, CAIRO_ANTIALIAS_GRAY);
    pango_cairo_context_set_font_options(pango_layout_get_context(t.layout), options);
    pango_context_set_round_glyph_positions(pango_layout_get_context(t.layout), FALSE);
    cairo_font_options_destroy(options);
    PangoFontDescription *d = pango_font_description_from_string("Albert Sans");
    pango_font_description_set_absolute_size(d, px(size) * PANGO_SCALE);
    pango_font_description_set_weight(d, (PangoWeight)weight);
    pango_layout_set_font_description(t.layout, d);
    pango_font_description_free(d);
    PangoAttrList *attrs = pango_attr_list_new();
    pango_attr_list_insert(attrs, pango_attr_letter_spacing_new(
                                      (int)(spacing_em * px(size) * PANGO_SCALE)));
    pango_layout_set_attributes(t.layout, attrs);
    pango_attr_list_unref(attrs);
    pango_layout_set_text(t.layout, str, -1);
    pango_layout_get_pixel_size(t.layout, &t.w, &t.h);
    return t;
}

static void text_show(cairo_t *cr, struct text *t, double x, double y, double alpha)
{
    cairo_set_source_rgba(cr, 1, 1, 1, alpha);
    cairo_move_to(cr, x, y);
    pango_cairo_show_layout(cr, t->layout);
    g_object_unref(t->layout);
}

/* One line, centred on cx, in a box 1.2 times the type size tall as the
 * artboard's lines are. Returns that height. */
static double line(cairo_t *cr, const char *str, double size, int weight, double alpha,
                   double cx, double y, double spacing_em)
{
    struct text t = text_make(cr, str, size, weight, spacing_em);
    double box = px(size) * 1.2;
    text_show(cr, &t, cx - t.w / 2.0, y + (box - t.h) / 2, alpha);
    return box;
}

static void logo(cairo_t *cr, double x, double y, double size)
{
    cairo_save(cr);
    cairo_translate(cr, x, y);
    cairo_scale(cr, size / 80, size / 80);
    cairo_pattern_t *ice = cairo_pattern_create_linear(0, 0, 0, 80);
    stop(ice, 0, 0xffffff, 1);
    stop(ice, 1, 0x68d6ff, 1);
    cairo_set_source(cr, ice);
    const double faces[][8] = {
        { 14, 10, 31, 1, 69, 20, 51, 29 },
        { 11, 12, 28, 21, 28, 70, 11, 80 },
        { 30, 40, 70, 21, 70, 39, 30, 60 },
    };
    for (int i = 0; i < 3; ++i) {
        cairo_move_to(cr, faces[i][0], faces[i][1]);
        for (int j = 2; j < 8; j += 2)
            cairo_line_to(cr, faces[i][j], faces[i][j + 1]);
        cairo_close_path(cr);
    }
    cairo_fill(cr);
    cairo_pattern_destroy(ice);
    cairo_set_source_rgb(cr, .88, 1, .03);
    cairo_rectangle(cr, 41, 66, 29, 8);
    cairo_fill(cr);
    cairo_restore(cr);
}

/* The Windows mark: four equal panes. */
static void windows_mark(cairo_t *cr, double x, double y, double size)
{
    double gap = size * 0.055, pane = (size - gap) / 2;
    cairo_pattern_t *blue = cairo_pattern_create_linear(x, y, x, y + size);
    stop(blue, 0, 0x44cdff, 1);
    stop(blue, 1, 0x008cff, 1);
    cairo_set_source(cr, blue);
    cairo_pattern_destroy(blue);
    for (int i = 0; i < 4; i++)
        cairo_rectangle(cr, x + (i % 2) * (pane + gap), y + (i / 2) * (pane + gap), pane, pane);
    cairo_fill(cr);
}

/* The line icons are white-on-clear pictures drawn when the package is
 * built (the SVG files in assets), used here as stencils. */
static void icon(cairo_t *cr, const char *name, double x, double y, double size, double alpha)
{
    static struct { char name[16]; cairo_surface_t *s; } cache[8];
    cairo_surface_t *s = NULL;
    for (int i = 0; i < 8; i++) {
        if (cache[i].s && !strcmp(cache[i].name, name)) {
            s = cache[i].s;
            break;
        }
        if (!cache[i].s) {
            char path[400];
            snprintf(path, sizeof path, "%s/%s.png", assets_dir, name);
            s = cairo_image_surface_create_from_png(path);
            if (cairo_surface_status(s) != CAIRO_STATUS_SUCCESS) {
                cairo_surface_destroy(s);
                return;
            }
            snprintf(cache[i].name, sizeof cache[i].name, "%s", name);
            cache[i].s = s;
            break;
        }
    }
    if (!s)
        return;
    double k = size / cairo_image_surface_get_width(s);
    cairo_save(cr);
    cairo_translate(cr, x, y);
    cairo_scale(cr, k, k);
    cairo_set_source_rgba(cr, 1, 1, 1, alpha);
    if (!strcmp(name, "restore"))
        cairo_set_source_rgb(cr, .92, .68, 1);
    cairo_mask_surface(cr, s, 0, 0);
    cairo_restore(cr);
}

/* Fit the artwork by width on tall screens. Extend the edges into the
 * letterbox area so the figures and the central controls never collide. */
static cairo_surface_t *backdrop(int w, int h)
{
    static cairo_surface_t *cached;
    if (cached && cairo_image_surface_get_width(cached) == w &&
        cairo_image_surface_get_height(cached) == h)
        return cached;
    if (cached)
        cairo_surface_destroy(cached);
    cached = cairo_image_surface_create(CAIRO_FORMAT_RGB24, w, h);
    cairo_t *cr = cairo_create(cached);
    cairo_set_source_rgb(cr, .025, .05, .24);
    cairo_paint(cr);
    char path[400];
    snprintf(path, sizeof path, "%s/selector.png", assets_dir);
    cairo_surface_t *image = cairo_image_surface_create_from_png(path);
    if (cairo_surface_status(image) == CAIRO_STATUS_SUCCESS) {
        double scale = fmin((double)w / cairo_image_surface_get_width(image),
                            (double)h / cairo_image_surface_get_height(image));
        cairo_translate(cr, (w - scale * cairo_image_surface_get_width(image)) / 2,
                            (h - scale * cairo_image_surface_get_height(image)) / 2);
        cairo_scale(cr, scale, scale);
        cairo_set_source_surface(cr, image, 0, 0);
        cairo_pattern_set_extend(cairo_get_source(cr), CAIRO_EXTEND_PAD);
        cairo_paint(cr);
    }
    cairo_surface_destroy(image);
    cairo_destroy(cr);
    return cached;
}

static void fitted(cairo_t *cr, const char *str, double size, int weight,
                   double cx, double cy, double width, double alpha)
{
    struct text t = text_make(cr, str, size, weight, -.008);
    if (t.w > width) {
        double adjusted = size * fmax(.82, width / t.w);
        g_object_unref(t.layout);
        t = text_make(cr, str, adjusted, weight, -.008);
    }
    if (t.w > width) {
        pango_layout_set_width(t.layout, (int)(width * PANGO_SCALE));
        pango_layout_set_ellipsize(t.layout, PANGO_ELLIPSIZE_END);
        pango_layout_get_pixel_size(t.layout, &t.w, &t.h);
    }
    text_show(cr, &t, cx - t.w / 2., cy - t.h / 2., alpha);
}

static void card(cairo_t *cr, const struct sm_target *t, double cx, double cy,
                 double k, bool focused, bool is_default)
{
    double u = px(k), w = 164*u, h = 190*u, x = cx - w/2, y = cy - h/2;
    if (focused) {
        rounded(cr, x-5*u, y-5*u, w+10*u, h+10*u, 34*u);
        for (int i = 18; i >= 1; --i) {
            double opacity = .62 / (1 + i*i*.25);
            cairo_pattern_t *rim = css_linear(x, y, w, h, 130);
            stop(rim, 0, 0x28ecff, opacity);
            stop(rim, .35, 0x558cff, opacity);
            stop(rim, .7, 0xd476ff, opacity);
            stop(rim, 1, 0xffab72, opacity);
            cairo_set_line_width(cr, 2*i*u);
            cairo_set_source(cr, rim);
            cairo_stroke_preserve(cr);
            cairo_pattern_destroy(rim);
        }
        cairo_set_line_width(cr, 2.2*u);
        cairo_set_source_rgb(cr, .92, .97, 1);
        cairo_stroke(cr);
    }
    rounded(cr, x, y, w, h, 29*u);
    cairo_pattern_t *glass = css_linear(x, y, w, h, 150);
    stop(glass, 0, focused ? 0x85cfff : 0x435daa, .92);
    stop(glass, .28, focused ? 0x354ec6 : 0x182879, .85);
    stop(glass, .75, 0x050e48, .82);
    stop(glass, 1, focused ? 0x9e659c : 0x223087, .7);
    cairo_set_source(cr, glass);
    cairo_fill_preserve(cr);
    cairo_pattern_destroy(glass);
    cairo_set_source_rgba(cr, .82, .91, 1, focused ? .95 : .55);
    cairo_set_line_width(cr, 1.2*u);
    cairo_stroke(cr);
    if (t->kind == K_PRISMOS)
        logo(cr, cx-38*u, y+29*u, 76*u);
    else if (t->kind == K_WINDOWS)
        windows_mark(cr, cx-30*u, y+41*u, 60*u);
    else
        icon(cr, t->kind == K_RESTORE ? "restore" : t->kind == K_USB ? "usb" : "disk",
             cx-35*u, y+35*u, 70*u, 1);
    fitted(cr, t->name, 18*k, 600, cx, y+134*u, w-12*u, 1);
    fitted(cr, is_default ? tr("Starts by default") : t->where,
           13*k, 450, cx, y+156*u, w-10*u, .91);
}

struct piece {
    enum { P_CAP, P_ARROW_L, P_ARROW_R, P_ARROW_U, P_ARROW_D, P_TEXT, P_GAP } type;
    const char *str;
    double min;
};

static double piece_width(cairo_t *cr, const struct piece *p)
{
    switch (p->type) {
    case P_GAP:
        return px(p->min);
    case P_TEXT: {
        struct text t = text_make(cr, p->str, 13.5, 400, -0.006);
        g_object_unref(t.layout);
        return t.w;
    }
    case P_CAP: {
        struct text t = text_make(cr, p->str, 12.5, 550, -0.006);
        g_object_unref(t.layout);
        double w = t.w + px(16);
        return w < px(p->min) ? px(p->min) : w;
    }
    default:
        return px(26);
    }
}

static void cap_box(cairo_t *cr, double x, double y, double w)
{
    rounded(cr, x, y + px(1), w, px(26), px(7));
    cairo_set_source_rgba(cr, 0, 0, 0, 0.17);
    cairo_fill(cr);
    rounded(cr, x, y, w, px(26), px(7));
    cairo_set_source_rgba(cr, 0.12, 0.21, 0.54, .66);
    cairo_fill(cr);
    rounded(cr, x, y, w, px(26), px(7));
    cairo_set_source_rgba(cr, 1, 1, 1, 0.10);
    cairo_fill(cr);
    rounded(cr, x + px(0.5), y + px(0.5), w - px(1), px(25), px(6.5));
    cairo_set_source_rgba(cr, 1, 1, 1, 0.18);
    cairo_set_line_width(cr, px(1));
    cairo_stroke(cr);
}

/* The key hints: a centred run of key caps and words, 26 high from y. */
static void hints(cairo_t *cr, const struct piece *p, int n, double cx, double y)
{
    double total = 0;
    for (int i = 0; i < n; i++)
        total += piece_width(cr, &p[i]);
    double x = cx - total / 2;
    for (int i = 0; i < n; i++) {
        double w = piece_width(cr, &p[i]);
        if (p[i].type == P_TEXT) {
            struct text t = text_make(cr, p[i].str, 13.5, 400, -0.006);
            text_show(cr, &t, x, y + (px(26) - t.h) / 2, 0.72);
        } else if (p[i].type == P_CAP) {
            cap_box(cr, x, y, w);
            struct text t = text_make(cr, p[i].str, 12.5, 550, -0.006);
            text_show(cr, &t, x + (w - t.w) / 2, y + (px(26) - t.h) / 2, 1);
        } else if (p[i].type != P_GAP) {
            cap_box(cr, x, y, w);
            cairo_save(cr);
            cairo_translate(cr, x + w / 2, y + px(13));
            cairo_rotate(cr, p[i].type == P_ARROW_R ? M_PI : p[i].type == P_ARROW_U ? M_PI / 2
                             : p[i].type == P_ARROW_D ? -M_PI / 2 : 0);
            cairo_move_to(cr, px(5), 0);
            cairo_line_to(cr, px(-5), 0);
            cairo_move_to(cr, px(-1.5), px(-3.5));
            cairo_line_to(cr, px(-5), 0);
            cairo_line_to(cr, px(-1.5), px(3.5));
            cairo_set_source_rgb(cr, 1, 1, 1);
            cairo_set_line_width(cr, px(1.3));
            cairo_set_line_cap(cr, CAIRO_LINE_CAP_ROUND);
            cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND);
            cairo_stroke(cr);
            cairo_restore(cr);
        }
        x += w;
    }
}

/* A corner button. `right` anchors it to x by its right edge. Returns its
 * width. */
static double corner(cairo_t *cr, const char *name, const char *label, double x, double y,
                   bool right, bool focused)
{
    struct text t = text_make(cr, label, 13, 400, -0.006);
    double w = px(16) + px(8) + t.w, h = px(16);
    double left = right ? x - w : x;
    if (focused) {
        rounded(cr, left - px(10), y - px(7), w + px(20), h + px(14), px(8));
        cairo_set_source_rgba(cr, 1, 1, 1, 0.07);
        cairo_fill(cr);
        rounded(cr, left - px(10), y - px(7), w + px(20), h + px(14), px(8));
        cairo_set_source_rgba(cr, 0.56, 0.71, 1, 0.6);
        cairo_set_line_width(cr, px(1.5));
        cairo_stroke(cr);
    }
    icon(cr, name, left, y + (h - px(16)) / 2, px(16), focused ? 1 : 0.72);
    text_show(cr, &t, left + px(24), y + (h - t.h) / 2, focused ? 1 : 0.72);
    return w;
}

static void header(cairo_t *cr, const struct sm_ui *ui, double top, const char *title,
                   const char *sub)
{
    double cx = ui->w / 2.0;
    logo(cr, cx - px(23), top, px(46));
    double y = top + px(46) + px(12);
    y += line(cr, title, 34, 300, 1, cx, y, -0.01) + px(12);
    if (sub && *sub)
        line(cr, sub, 15, 400, 0.72, cx, y, -0.006);
}

static void tiles_view(cairo_t *cr, const struct sm_ui *ui, double top)
{
    char title[200], sub[300] = "";
    const struct sm_target *sel = &ui->targets[ui->selected];
    const struct sm_target *def = &ui->targets[ui->default_index];
    if (ui->starting) {
        snprintf(title, sizeof title, "%s", tr("Choose what to start"));
        snprintf(sub, sizeof sub, tr("Starting %s"), sel->name);
    } else if (ui->countdown >= 0) {
        int left = (int)ceil(ui->countdown);
        snprintf(title, sizeof title, "%s", tr("Choose what to start"));
        snprintf(sub, sizeof sub,
                 left == 1 ? tr("Starting %s in %d second") : tr("Starting %s in %d seconds"),
                 def->name, left);
    } else {
        snprintf(title, sizeof title, "%s", tr("Choose what to start"));
        if (ui->focus == F_FIRMWARE)
            snprintf(sub, sizeof sub, "%s", tr("Restart into the settings built into this PC."));
        else if (ui->focus == F_SHUTDOWN)
            snprintf(sub, sizeof sub, "%s", tr("Turn this PC off."));
        else if (sel->kind == K_RESTORE)
            snprintf(sub, sizeof sub, "%s", tr("Start Prism OS as it was on an earlier day."));
        else if (ui->selected == ui->default_index)
            snprintf(sub, sizeof sub, tr("This PC starts %s by default."), sel->name);
        else
            snprintf(sub, sizeof sub, tr("This PC will start %s this once, then go back to %s."),
                     sel->name, def->name);
    }
    double cx = ui->w / 2.;
    logo(cr, cx - px(40), top + px(48), px(80));
    fitted(cr, title, 40, 600, cx, top + px(160), px(740), 1);
    /* Keep long device lists legible. Arrow keys scroll the visible window. */
    int shown = ui->count < 4 ? ui->count : 4;
    int first = ui->selected > 1 ? ui->selected - 1 : 0;
    if (first + shown > ui->count)
        first = ui->count - shown;
    double k = fmin(1, 600. / (202 * shown - 38));
    for (int i = first; i < first + shown; i++) {
        double x = cx + px((i - first - (shown - 1) / 2.) * 202 * k);
        card(cr, &ui->targets[i], x, top + px(342), k,
             i == ui->selected && ui->focus == F_TILES, i == ui->default_index);
    }

    if (ui->starting) {
        fitted(cr, sub, 16, 500, cx, ui->h - px(52), px(600), .95);
        return;
    }
    if (shown < ui->count) {
        char position[32];
        snprintf(position, sizeof position, "%d / %d", ui->selected + 1, ui->count);
        line(cr, position, 16, 500, .9, cx, top + px(456), 0);
    }

    const struct piece keys[] = {
        { P_ARROW_L, NULL, 0 }, { P_GAP, NULL, 8 }, { P_ARROW_R, NULL, 0 }, { P_GAP, NULL, 8 },
        { P_TEXT, tr("Choose"), 0 }, { P_GAP, NULL, 34 },
        { P_CAP, "Enter", 54 }, { P_GAP, NULL, 8 }, { P_TEXT, tr("Start"), 0 }, { P_GAP, NULL, 34 },
        { P_CAP, "Ctrl", 46 }, { P_GAP, NULL, 8 }, { P_TEXT, "+", 0 }, { P_GAP, NULL, 8 },
        { P_CAP, "Enter", 54 }, { P_GAP, NULL, 8 }, { P_TEXT, tr("Set as default"), 0 },
    };
    hints(cr, keys, sizeof keys / sizeof *keys, ui->w / 2.0, top + px(572));

    double fy = ui->h - px(60);
    /* The middle line sits halfway between the two corner buttons, which
     * are not the same width. */
    double left_end = px(44), right_start;
    if (ui->firmware)
        left_end += corner(cr, "gear", tr("PC firmware settings"), px(44), fy, false,
                           ui->focus == F_FIRMWARE);
    right_start = ui->w - px(44)
                - corner(cr, "power", tr("Shut down"), ui->w - px(44), fy, true,
                         ui->focus == F_SHUTDOWN);
    double room = 2 * fmin(cx - left_end, right_start - cx) - px(22);
    if (room > 0)
        fitted(cr, sub, 16, 500, cx, fy + px(8), room, .95);
}

static void points_view(cairo_t *cr, const struct sm_ui *ui, double top)
{
    header(cr, ui, top + px(96), tr("Restore points"),
           tr("Start Prism OS as it was then, to look. Nothing on the disk changes."));
    double w = px(560), rh = px(52), x = (ui->w - w) / 2, y = top + px(300);
    int rows = (int)((ui->h - px(150) - y) / rh);
    if (rows > ui->point_count)
        rows = ui->point_count;
    int first = ui->point_selected - rows + 1;
    if (first < 0)
        first = 0;
    for (int i = 0; i < rows; i++, y += rh) {
        int n = first + i;
        bool on = n == ui->point_selected;
        if (on) {
            rounded(cr, x, y + px(2), w, rh - px(4), px(12));
            cairo_set_source_rgba(cr, 0.56, 0.71, 1, 0.16);
            cairo_fill(cr);
            rounded(cr, x + px(0.5), y + px(2.5), w - px(1), rh - px(5), px(11.5));
            cairo_set_source_rgba(cr, 0.56, 0.71, 1, 0.5);
            cairo_set_line_width(cr, px(1));
            cairo_stroke(cr);
        }
        struct text t = text_make(cr, ui->points[n].title, 16, on ? 550 : 450, -0.006);
        text_show(cr, &t, x + px(22), y + (rh - t.h) / 2, on ? 1 : 0.72);
    }
    const struct piece keys[] = {
        { P_ARROW_U, NULL, 0 }, { P_GAP, NULL, 8 }, { P_ARROW_D, NULL, 0 }, { P_GAP, NULL, 8 },
        { P_TEXT, tr("choose"), 0 }, { P_GAP, NULL, 34 },
        { P_CAP, "Enter", 54 }, { P_GAP, NULL, 8 }, { P_TEXT, tr("start"), 0 }, { P_GAP, NULL, 34 },
        { P_CAP, "Esc", 46 }, { P_GAP, NULL, 8 }, { P_TEXT, tr("back"), 0 },
    };
    hints(cr, keys, sizeof keys / sizeof *keys, ui->w / 2.0, top + px(572));
}

static void password_view(cairo_t *cr, const struct sm_ui *ui, double top)
{
    header(cr, ui, top + px(96), ui->prompt,
           ui->checking ? tr("Checking the password")
           : ui->wrong ? tr("That password is not right. Try again.") : "");
    double w = px(360), h = px(46), x = (ui->w - w) / 2, y = top + px(360);
    rounded(cr, x, y, w, h, px(10));
    cairo_set_source_rgba(cr, 1, 1, 1, 0.08);
    cairo_fill(cr);
    rounded(cr, x + px(0.75), y + px(0.75), w - px(1.5), h - px(1.5), px(9.25));
    cairo_pattern_t *p = css_linear(x, y, w, h, 135);
    accent(p);
    cairo_set_source(cr, p);
    cairo_set_line_width(cr, px(1.5));
    cairo_stroke(cr);
    cairo_pattern_destroy(p);
    /* Dots, never the letters. A long password stops adding dots. */
    int dots = ui->typed > 24 ? 24 : ui->typed;
    double step = px(12), dx = ui->w / 2.0 - (dots - 1) * step / 2;
    cairo_set_source_rgb(cr, 1, 1, 1);
    for (int i = 0; i < dots; i++) {
        cairo_arc(cr, dx + i * step, y + h / 2, px(3.5), 0, 2 * M_PI);
        cairo_fill(cr);
    }
    const struct piece keys[] = {
        { P_CAP, "Enter", 54 }, { P_GAP, NULL, 8 }, { P_TEXT, tr("start"), 0 }, { P_GAP, NULL, 34 },
        { P_CAP, "Esc", 46 }, { P_GAP, NULL, 8 }, { P_TEXT, tr("back"), 0 },
    };
    hints(cr, keys, sizeof keys / sizeof *keys, ui->w / 2.0, top + px(572));
}

void sm_ui_draw(cairo_t *cr, const struct sm_ui *ui)
{
    double sx = ui->w / 1440.0, sy = ui->h / 900.0;
    S = sx < sy ? sx : sy;
    double top = (ui->h - 900 * S) / 2;

    cairo_set_source_surface(cr, backdrop(ui->w, ui->h), 0, 0);
    cairo_paint(cr);

    if (ui->view != V_TILES) {
        cairo_set_source_rgba(cr, .015, .025, .13, .68);
        cairo_paint(cr);
    }
    switch (ui->view) {
    case V_TILES:
        S = fmin(ui->w / 1280., ui->h / 720.);
        tiles_view(cr, ui, (ui->h - 720 * S) / 2);
        break;
    case V_POINTS:
        points_view(cr, ui, top);
        break;
    case V_PASSWORD:
        password_view(cr, ui, top);
        break;
    case V_MESSAGE:
        logo(cr, ui->w / 2.0 - px(23), ui->h / 2.0 - px(60), px(46));
        line(cr, ui->message, 24, 300, 1, ui->w / 2.0, ui->h / 2.0 + px(4), -0.01);
        break;
    }
}
