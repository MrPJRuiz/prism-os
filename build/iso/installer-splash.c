// Best-effort early boot artwork on a compatible firmware framebuffer.
// Leave the console alone on other formats and on diagnostic boots.
#include <fcntl.h>
#include <linux/fb.h>
#include <stdint.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

int main(void)
{
    struct fb_var_screeninfo v;
    struct fb_fix_screeninfo f;
    int fd = open("/dev/fb0", O_RDWR);
    if (fd < 0 || ioctl(fd, FBIOGET_VSCREENINFO, &v) || ioctl(fd, FBIOGET_FSCREENINFO, &f)
        || v.bits_per_pixel != 32 || v.red.offset != 16 || v.green.offset != 8
        || v.blue.offset || v.xoffset || v.yoffset || !v.xres || !v.yres
        || v.xres > f.line_length / 4 || (uint64_t)v.yres * f.line_length > f.smem_len)
        return 0;
    int img = open("/loading.bgra", O_RDONLY);
    if (img < 0)
        img = open("/run/loading.bgra", O_RDONLY);
    if (img < 0 || lseek(img, 0, SEEK_END) != 1280 * 720 * 4)
        return 0;
    const uint32_t *src = mmap(NULL, 1280 * 720 * 4, PROT_READ, MAP_PRIVATE, img, 0);
    char *screen = mmap(NULL, f.smem_len, PROT_WRITE, MAP_SHARED, fd, 0);
    if (screen == MAP_FAILED || src == MAP_FAILED)
        return 0;
    for (unsigned y = 0; y < v.yres; ++y) {
        uint32_t *row = (uint32_t *)(screen + y * f.line_length);
        const uint32_t *line = src + (y * 720 / v.yres) * 1280;
        for (unsigned x = 0; x < v.xres; ++x)
            row[x] = line[x * 1280 / v.xres];
    }
    return 0;
}
