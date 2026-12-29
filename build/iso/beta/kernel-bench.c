// Static PID 1 for a disposable KVM guest. Run the identical binary on both kernels.
#define _GNU_SOURCE
#include <fcntl.h>
#include <sched.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/syscall.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define CHECK(x) do { if (!(x)) { perror(#x); _exit(1); } } while (0)

static long long now(void)
{
    struct timespec ts;
    CHECK(clock_gettime(CLOCK_MONOTONIC_RAW, &ts) == 0);
    return ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

int main(void)
{
    if (getpid() != 1) return 1;
    struct utsname u;
    CHECK(uname(&u) == 0);
    printf("Kernel %s %s\n", u.release, u.version);
    cpu_set_t set;
    CPU_ZERO(&set);
    CPU_SET(0, &set);
    CHECK(sched_setaffinity(0, sizeof(set), &set) == 0);
    CHECK(mount("tmpfs", "/tmp", "tmpfs", 0, NULL) == 0);
    int a[2], b[2];
    CHECK(pipe(a) == 0 && pipe(b) == 0);
    char c = 0;
    enum { rounds = 6, calls = 1000000, trips = 50000, files = 30000 };
    pid_t pid = fork();
    CHECK(pid >= 0);
    if (!pid) {
        close(a[1]);
        close(b[0]);
        for (int i = 0; i < rounds * trips; i++) {
            CHECK(read(a[0], &c, 1) == 1);
            CHECK(write(b[1], &c, 1) == 1);
        }
        _exit(0);
    }
    close(a[0]);
    close(b[1]);
    for (int r = 0; r < rounds; r++) {
        long long t = now();
        for (int i = 0; i < calls; i++) syscall(SYS_getpid);
        long long t1 = now();
        for (int i = 0; i < trips; i++) {
            CHECK(write(a[1], &c, 1) == 1);
            CHECK(read(b[0], &c, 1) == 1);
        }
        long long t2 = now();
        for (int i = 0; i < files; i++) {
            int fd = open("/tmp/test", O_CREAT | O_EXCL | O_RDWR, 0600);
            CHECK(fd >= 0 && close(fd) == 0 && unlink("/tmp/test") == 0);
        }
        long long t3 = now();
        if (r) printf("RESULT %s %.3f %.3f %.3f\n", u.release,
                      (t1-t)/(double)calls, (t2-t1)/(double)trips, (t3-t2)/(double)files);
        fflush(stdout);
    }
    int status;
    CHECK(wait(&status) == pid && status == 0);
    reboot(RB_POWER_OFF);
    return 1;
}
