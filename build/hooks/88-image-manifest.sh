# Records every package the image ships, with its exact version. The
# permission prompt (prismos-system-dialogs) treats a package as part of Prism
# OS when its installed version is on this list, since it then came from
# this signed build, or when apt says that version comes from a trusted
# archive. A package's own Maintainer field proves nothing, so it is not used.
install -d /usr/share/prismos
dpkg-query -W -f='${Package}\t${Version}\n' | sort > /usr/share/prismos/image-packages
wc -l < /usr/share/prismos/image-packages
