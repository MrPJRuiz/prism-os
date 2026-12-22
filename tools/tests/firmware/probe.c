// SPDX-License-Identifier: GPL-2.0
/* VM-only fixture. No physical I/O. */
#include <linux/module.h>
#include <linux/acpi.h>
#include <linux/i2c.h>
static u32 functions(struct i2c_adapter *a) { return I2C_FUNC_I2C; }
static int transfer(struct i2c_adapter *a, struct i2c_msg *m, int n) { return -ENXIO; }
static const struct i2c_algorithm algo = { .functionality = functions, .xfer = transfer };
static struct i2c_adapter bus = { .owner = THIS_MODULE, .name = "Prism VM test", .algo = &algo };
static int __init start(void)
{
    struct acpi_device *dev = acpi_dev_get_first_match_dev("PRSM0001", NULL, -1);
    if (!dev)
        return -ENODEV;
    ACPI_COMPANION_SET(&bus.dev, dev);
    bus.dev.parent = &dev->dev;
    return i2c_add_adapter(&bus);
}
module_init(start);
MODULE_DESCRIPTION("Prism virtual I2C test adapter");
MODULE_LICENSE("GPL");
