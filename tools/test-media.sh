#!/bin/bash
# QA dependencies only: webp, libheif-examples, libgdk-pixbuf2.0-bin,
# gstreamer1.0-tools and mpv. Pass the path to the compiled Qt probe.
set -euo pipefail
probe=$(realpath "${1:?Pass the compiled test-media-qt executable}")
test -x "$probe"
dir=$(mktemp -d)
trap 'cd /; rm -rf -- "${dir:?}"' EXIT
cd "$dir"
export XDG_CACHE_HOME=$dir/cache
ff() { ffmpeg -nostdin -loglevel error -xerror "$@"; }

ff -f lavfi -i testsrc2=size=160x96 -frames:v 1 original.png
ff -i original.png -pix_fmt rgb48be deep.png
ff -i original.png -vf "format=rgba,geq=r='r(X,Y)':g='g(X,Y)':b='b(X,Y)':a='if(lt(X,4),0,255)'" alpha.png
cwebp -quiet -lossless alpha.png -o alpha.webp
cwebp -quiet original.png -o lossy.WEBP
img2webp -d 200 original.png alpha.png -o anim.webp
heif-enc -q 88 original.png -o normal.HEIC
heif-enc -b 10 deep.png -o ten.heic
heif-enc alpha.png -o alpha.heif
heif-enc -A original.png -o original.avif
ff -i original.png -c:v libjxl original.jxl
heif-info ten.heic >info
grep -q 'bit depth: 10' info
heif-thumbnailer -s 80 ten.heic thumb.png
images=(alpha.webp lossy.WEBP anim.webp normal.HEIC ten.heic alpha.heif original.avif original.jxl)
for image in "${images[@]}"; do
    gdk-pixbuf-thumbnailer -s 80 "$image" "$image.png"
    test "$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$image.png")" = 80,48
done
unset QT_PLUGIN_PATH
"$probe" "${images[@]}"
lib=/opt/prism68/lib
QT_PLUGIN_PATH=$lib/qt6/plugins "$lib/ld-linux-x86-64.so.2" --library-path "$lib" "$probe" "${images[@]}"
echo 'Both Qt runtimes and GTK passed'

video() {
    ff -f lavfi -i "testsrc2=size=$1:rate=6" -frames:v 6 -threads 2 -c:v "$2" "${@:3}" "$1-$2.mkv"
    ff -i "$1-$2.mkv" -f null -
    timeout 15 mpv --no-config --vo=null --ao=null --no-quiet --untimed "$1-$2.mkv" >mpv.log
    grep -q 'End of file' mpv.log
}
for codec in libx264 libx265 libvpx libvpx-vp9 libaom-av1 mpeg4 mpeg2video prores_ks; do
    args=()
    case $codec in
        libx265) args=(-x265-params pools=2:log-level=error -pix_fmt yuv420p10le);;
        libaom-av1) args=(-cpu-used 8);;
    esac
    video 640x360 "$codec" "${args[@]}"
    timeout 15 gst-launch-1.0 -q filesrc location="640x360-$codec.mkv" ! decodebin ! videoconvert ! fakesink sync=false
    echo "$codec passed"
done
# Let GStreamer select a decoder, including below the minimum hardware height.
# Check the actual frame count so a pipeline that only reaches EOS cannot pass.
gst-inspect-1.0 prismav1dec >/dev/null
video 160x96 libaom-av1 -cpu-used 8
for mode in decodebin decodebin3; do
    for size in 160x96 640x360; do
        timeout 15 gst-launch-1.0 -v filesrc location="$size-libaom-av1.mkv" ! "$mode" ! \
            videoconvert ! video/x-raw,format=I420 ! filesink location=decoded.raw >pipeline.log
        test "$(stat -c %s decoded.raw)" -eq "$(( ${size%x*} * ${size#*x} * 3 / 2 * 6 ))"
        echo "$mode $size: $(grep -m1 -oE '[[:alnum:]]+:[[:alnum:]-]+\.GstPad:src: caps = video/x-raw' pipeline.log)"
    done
done

# On software-only machines the normal parser chooses temporal units, so also
# exercise the adapter with the frame alignment negotiated by GPU decoders.
for decoder in prismav1dec av1dec; do
    alignment=frame
    if [[ $decoder == av1dec ]]; then alignment=tu; fi
    timeout 15 gst-launch-1.0 -q filesrc location=160x96-libaom-av1.mkv ! matroskademux ! \
        av1parse ! "video/x-av1,alignment=$alignment" ! "$decoder" ! videoconvert ! \
        video/x-raw,format=I420 ! filesink location="$decoder.raw"
done
test "$(stat -c %s prismav1dec.raw)" -eq "$((160 * 96 * 3 / 2 * 6))"
cmp prismav1dec.raw av1dec.raw
echo 'Frame-aligned fallback matches native software output'
