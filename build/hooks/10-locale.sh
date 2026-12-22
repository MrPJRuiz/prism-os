# Generate every selectable language, defaulting to US English.
for code in $(grep -v '^#' /usr/share/prismos-live/languages | cut -f 1); do
    sed -i "s/^# *\($code\(\.UTF-8\)\{0,1\} UTF-8\)/\1/" /etc/locale.gen
done
locale-gen
update-locale LANG=en_US.UTF-8

echo prism > /etc/hostname
