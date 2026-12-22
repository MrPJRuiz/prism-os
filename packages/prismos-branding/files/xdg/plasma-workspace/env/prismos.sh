# Sourced by startplasma before anything in the session starts; Plasma then
# hands the resulting environment to systemd and D-Bus, so every app sees it.

# /usr/share/prismos holds the renamed launchers and the reworded interface
# text. systemd's environment.d puts it first, but Kicksecure's profile.d
# script rewrites XDG_DATA_DIRS during login and startplasma imports that
# version over it, so it is put back here.
case ":${XDG_DATA_DIRS:-}:" in
    *:/usr/share/prismos:*) ;;
    *) export XDG_DATA_DIRS="/usr/share/prismos:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" ;;
esac

# Keep the selected regional formats. Never override a US session with UK dates.
# Programs that go by LC_MESSAGES or LANG and never look at LANGUAGE (Firefox,
# LibreOffice, Java) spoke the regional format's language: English menus for
# someone who reads German and keeps UK formats. The locale is made by
# system-language.
if [ -n "${LANGUAGE:-}" ] && [ -z "${LC_ALL:-}${LC_MESSAGES:-}" ]; then
    code=${LANGUAGE%%:*}
    case $code in
        '' | *[!A-Za-z_]*) ;;
        *)
            case "${LANG:-C}" in
                "$code".* | "$code"_*) ;;
                *)
                    locale=$(timeout -k 1 2 locale -a 2>/dev/null </dev/null | grep -iE "^${code}(_[A-Z]{2})?\.utf-?8\$" | head -n 1)
                    [ -n "$locale" ] && export LC_MESSAGES="$locale"
                    unset locale
                    ;;
            esac
            ;;
    esac
    unset code
fi

# The Files sidebar for a new account: the personal folders in File
# Explorer's order, without KDE's Network, Recent and Search sections. Files
# would otherwise write KDE's own list on first start.
places="${XDG_DATA_HOME:-$HOME/.local/share}/user-places.xbel"
if [ ! -e "$places" ] && [ -r /usr/share/prismos/places/user-places.xbel ]; then
    command -v xdg-user-dirs-update >/dev/null && xdg-user-dirs-update >/dev/null 2>&1
    dir() { d=$(xdg-user-dir "$1" 2>/dev/null); echo "${d:-$HOME/$2}"; }
    mkdir -p "$(dirname "$places")"
    sed -e "s|@HOME@|$HOME|" \
        -e "s|@DESKTOP@|$(dir DESKTOP Desktop)|" \
        -e "s|@DOCUMENTS@|$(dir DOCUMENTS Documents)|" \
        -e "s|@DOWNLOAD@|$(dir DOWNLOAD Downloads)|" \
        -e "s|@PICTURES@|$(dir PICTURES Pictures)|" \
        -e "s|@MUSIC@|$(dir MUSIC Music)|" \
        -e "s|@VIDEOS@|$(dir VIDEOS Videos)|" \
        /usr/share/prismos/places/user-places.xbel > "$places"

    # Documents opens in the Details view, as it does in File Explorer;
    # every other folder keeps the icon view. The timestamp lies in the
    # future because Files ignores folder settings older than its own first
    # start, which comes after this.
    docs=$(dir DOCUMENTS Documents)
    if [ -d "$docs" ] && [ ! -e "$docs/.directory" ]; then
        printf '[Dolphin]\nTimestamp=2100,1,1,0,0,0\nVersion=4\nViewMode=1\n' > "$docs/.directory"
    fi
    unset -f dir
    unset docs
fi
unset places
