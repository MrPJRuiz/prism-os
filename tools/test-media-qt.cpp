// Build on Debian with g++ -fPIC test-media-qt.cpp -o probe $(pkg-config --cflags --libs Qt6Gui)
#include <QCoreApplication>
#include <QImageReader>
#include <QImage>
#include <cstdio>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    for (const auto &file : app.arguments().mid(1)) {
        QImageReader reader(file);
        reader.setAutoTransform(true);
        const auto frames = reader.imageCount();
        const auto image = reader.read();
        std::printf("Qt %s %s: %dx%d, %d frames, %d bits/pixel\n",
                    qVersion(), qPrintable(file), image.width(), image.height(), frames, image.depth());
        if (image.size() != QSize(160, 96) || image.pixelColor(6, 7) == image.pixelColor(103, 77))
            return 1;
        if (file.startsWith("alpha") && image.pixelColor(0, 0).alpha() != 0)
            return 2;
        if (file == "anim.webp" && (frames < 2 || reader.read().isNull()))
            return 3;
        if (file == "ten.heic" && image.depth() < 48)
            return 4;
        QImageReader preview(file);
        preview.setScaledSize(QSize(80, 48));
        if (preview.read().size() != QSize(80, 48))
            return 5;
    }
}
