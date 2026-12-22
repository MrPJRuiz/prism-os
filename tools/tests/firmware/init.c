#define _GNU_SOURCE
#include <fcntl.h>
#include <linux/keyctl.h>
#include <stdio.h>
#include <sys/reboot.h>
#include <sys/mount.h>
#include <sys/syscall.h>
#include <unistd.h>
#include <glob.h>
int main(void)
{
    int failures = 0;
    glob_t files = {0};
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    setbuf(stdout, NULL);
    if (!glob("/public*.der", 0, NULL, &files)) {
        for (size_t j=0;j<files.gl_pathc;j++) {
            char data[16384];
            int fd=open(files.gl_pathv[j], O_RDONLY);
            ssize_t size=read(fd,data,sizeof(data));
            close(fd);
            if (size<=0 || size==sizeof(data) ||
                syscall(SYS_add_key,"asymmetric",NULL,data,size,KEY_SPEC_PROCESS_KEYRING)<0) {
                perror(files.gl_pathv[j]);
                failures++;
            } else printf("accepted %s\n", files.gl_pathv[j]);
        }
        globfree(&files);
    }
    int fd=open("/probe.ko",O_RDONLY);
    if (syscall(SYS_finit_module,fd,"",0)<0) { perror("probe"); failures++; }
    if (glob("/sys/bus/i2c/devices/i2c-PRSM0002:*",0,NULL,&files)) failures++;
    else printf("enumerated %s\n",files.gl_pathv[0]);
    globfree(&files);
    if (glob("/sys/bus/i2c/devices/i2c-MSFT8000:*",0,NULL,&files) ||
        files.gl_pathc != 1) failures++;
    else printf("enumerated %s\n",files.gl_pathv[0]);
    printf("PRISM TEST failures=%d\n",failures);
    reboot(RB_POWER_OFF);
    return 1;
}
