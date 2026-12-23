# SDK only. Production Prism packages still target Debian.
FROM debian:trixie AS data
RUN apt-get update && apt-get install -y --no-install-recommends unicode-data unicode-cldr-core

FROM archlinux:base
RUN pacman -Syu --noconfirm --needed base-devel patchelf git cmake ninja python extra-cmake-modules \
    kwin powerdevil plasma-desktop plasma-workspace plasma-wayland-protocols plasma5support \
    kactivitymanagerd ksystemstats xdg-desktop-portal-kde ocean-sound-theme \
    layer-shell-qt libkscreen networkmanager-qt plasma-nm plasma-pa bluedevil \
    qt6-5compat qt6-shadertools qt6-tools qt6-wayland wayland-protocols vulkan-headers \
    packagekit-qt6 libpwquality flatpak hivex qtermwidget && \
    pacman -Q kwin plasma-workspace qt6-base kcoreaddons
COPY --from=data /usr/share/unicode/emoji/emoji-test.txt /usr/share/unicode/emoji/
COPY --from=data /usr/share/unicode/cldr/common/annotations/en.xml /usr/share/unicode/cldr/common/annotations/
COPY --from=data /usr/share/unicode/cldr/common/annotationsDerived/en.xml /usr/share/unicode/cldr/common/annotationsDerived/
WORKDIR /src
CMD ["bash", "tools/build-prism-next.sh", "/work"]
