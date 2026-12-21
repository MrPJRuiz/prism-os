#!/bin/bash
# Num Lock at the disk unlock prompt, which runs in the initramfs, so a
# numeric disk password can be typed on the number pad straight away. Only
# when Settings > Keyboard's "Num Lock when you sign in" is On, or is "As it
# was" and Num Lock was last left on: greeter-access keeps that in GRUB's
# environment, and the start-up menu passes it on as prismos.numlock=1. Never
# on by default on a laptop, whose number pad often shares the letter keys,
# where Num Lock would turn letters into digits.

check() {
    require_binaries setleds || return 1
    return 0
}

depends() {
    return 0
}

install() {
    inst_multiple setleds
    inst_hook cmdline 50 "$moddir/prismos-numlock.sh"
}
