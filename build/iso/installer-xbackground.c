// Set the X root pixmap while Calamares initializes. Xorg owns it until reset.
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

static uint32_t pixels[720][1280];

int main(void)
{
    if (fread(pixels, sizeof pixels, 1, stdin) != 1)
        return 1;
    Display *d = XOpenDisplay(NULL);
    if (!d)
        return 1;
    int s = DefaultScreen(d), w = DisplayWidth(d, s), h = DisplayHeight(d, s);
    Window root = RootWindow(d, s);
    XImage *image = XCreateImage(d, DefaultVisual(d, s), DefaultDepth(d, s),
                                 ZPixmap, 0, NULL, w, h, 32, 0);
    if (!image || image->bits_per_pixel != 32 || image->red_mask != 0xff0000)
        return 1;
    image->data = calloc(h, image->bytes_per_line);
    if (!image->data)
        return 1;
    for (int y = 0; y < h; ++y) {
        uint32_t *row = (uint32_t *)(image->data + y * image->bytes_per_line);
        for (int x = 0; x < w; ++x)
            row[x] = pixels[y * 720 / h][x * 1280 / w];
    }
    Pixmap p = XCreatePixmap(d, root, w, h, DefaultDepth(d, s));
    XPutImage(d, p, DefaultGC(d, s), image, 0, 0, 0, 0, w, h);
    XSetWindowBackgroundPixmap(d, root, p);
    XClearWindow(d, root);
    XFreePixmap(d, p);
    XDestroyImage(image);
    XCloseDisplay(d);
    return 0;
}
