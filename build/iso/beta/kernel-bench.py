"""Run with gcc14.bz, gcc16.bz and test.gz in the current directory.

Compile kernel-bench.c once with gcc -O2 -static -o init. Make test.gz
with find . | cpio -o -H newc | gzip -1 in a directory containing init,
an empty tmp directory and dev/console (character device 5,1).
"""
import csv
from pathlib import Path
import statistics
import subprocess


def boot(cc):
    output = subprocess.check_output([
        'qemu-system-x86_64', '-enable-kvm', '-cpu', 'host', '-smp', '2',
        '-m', '2G', '-nodefaults', '-display', 'none', '-nic', 'none',
        '-no-reboot', '-serial', 'stdio', '-kernel', f'gcc{cc}.bz',
        '-initrd', 'test.gz', '-append',
        'console=ttyS0 quiet loglevel=3 nokaslr panic=1 rdinit=/init',
    ], timeout=35, text=True)
    tag = 'RESULT 7.4.0-prism-beta' + {14: '3', 16: '4'}[cc] + ' '
    rows = [list(map(float, line.split()[2:])) for line in output.splitlines()
            if line.startswith(tag)]
    if len(rows) != 5 or any(len(row) != 3 for row in rows):
        raise RuntimeError(output[-800:])
    return rows


if __name__ == '__main__':
    metrics = ['getpid_ns', 'pipe_roundtrip_ns', 'tmpfs_create_close_unlink_ns']
    results = {14: [], 16: []}
    with Path('benchmark.csv').open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['boot', 'gcc', 'iteration', *metrics])
        for i, cc in enumerate([14, 16, 16, 14] * 4, 1):
            rows = boot(cc)
            for j, row in enumerate(rows, 1):
                writer.writerow([i, cc, j, *row])
            results[cc].append(list(map(statistics.median, zip(*rows))))
            f.flush()
    for j, name in enumerate(metrics):
        values = [[row[j] for row in results[cc]] for cc in (14, 16)]
        old, new = map(statistics.median, values)
        print(f'{name}  GCC14 {old:.2f}  GCC16 {new:.2f}  time {(new/old-1)*100:+.2f}%')
        print('Boot median ranges', [(min(v), max(v)) for v in values])
