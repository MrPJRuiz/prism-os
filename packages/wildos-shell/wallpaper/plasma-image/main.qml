/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Kai Uwe Broulik <kde@privat.broulik.de>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import WildOS.UI as UI
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.wallpapers.image as Wallpaper
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    // Wild OS: the window's real scale, made here rather than declared so
    // the wallpaper still loads, at Plasma's size, if the running shell
    // has an older org.wildos.shell in memory after an update.
    readonly property QtObject pixels: {
        try {
            return Qt.createQmlObject("import org.wildos.shell\nPixelRatio {}", root, "pixelratio");
        } catch (error) {
            return null;
        }
    }

    // used by WallpaperInterface for drag and drop
    onOpenUrlRequested: (url) => {
        if (root.pluginName === "org.kde.image") {
            const result = imageWallpaper.addUsersWallpaper(url);
            if (result.length > 0) {
                // Can be a file or a folder (KPackage)
                root.configuration.Image = result;
            }
        } else {
            imageWallpaper.addSlidePath(url);
            // Save drag and drop result
            root.configuration.SlidePaths = imageWallpaper.slidePaths;
        }
        root.configuration.writeConfig();
    }

    contextualActions: [
        PlasmaCore.Action {
            text: i18nd("plasma_wallpaper_org.kde.image", "Open Wallpaper Image")
            icon.name: "document-open"
            visible: root.pluginName === "org.kde.slideshow"
            onTriggered: imageView.mediaProxy.openModelImage();
        },
        PlasmaCore.Action {
            text: i18nd("plasma_wallpaper_org.kde.image", "Next Wallpaper Image")
            icon.name: "user-desktop"
            visible: root.pluginName === "org.kde.slideshow"
            onTriggered: imageWallpaper.nextSlide();
        }
    ]

    Connections {
		enabled: root.pluginName === "org.kde.slideshow"
        target: Qt.application
        function onAboutToQuit() {
            root.configuration.writeConfig(); // Save the last position
        }
    }

    Component.onCompleted: {
        if (root.pixels) {
            root.pixels.item = root;
        }
        // In case plasmashell crashes when the config dialog is opened
        root.configuration.PreviewImage = "null";
        root.loading = true; // delays ksplash until the wallpaper has been loaded
    }

    UI.DaylightClient {
        id: daylight
        active: root.pluginName === "org.kde.image"
            && String(root.configuration.Image) === "file://" + UI.Daylight.automatic
    }

    // Only the actual desktop drives the session palette. Settings previews,
    // lock screens and slideshows must never write a user's accent.
    readonly property string sceneAccent: {
        if (root.pluginName !== "org.kde.image" || UI.Theme.highContrast
                || (Qt.application.screens.length > 1 && root.Screen.name !== Qt.application.screens[0].name))
            return "";
        return UI.Daylight.accentFor(String(root.configuration.Image).replace(/^file:\/\//, ""));
    }
    onSceneAccentChanged: recolour.restart()
    Timer {
        id: recolour
        interval: 550
        running: true
        onTriggered: if (root.sceneAccent) UI.Theme.applySceneAccent(root.sceneAccent)
    }

    ImageStackView {
        id: imageView
        anchors.fill: parent

        SequentialAnimation on scale {
            running: daylight.active && !UI.Theme.reducedMotion && root.visible
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: 1.025; duration: 90000; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.025; to: 1; duration: 90000; easing.type: Easing.InOutSine }
            onStopped: imageView.scale = 1
        }

        fillMode: root.configuration.FillMode
        configColor: root.configuration.Color
        blur: root.configuration.Blur
        source: {
            if (root.pluginName === "org.kde.slideshow") {
                return imageWallpaper.image;
            }
            if (root.configuration.PreviewImage !== "null") {
                return root.configuration.PreviewImage;
            }
            const image = root.configuration.Image;
            if (daylight.active) {
                return "file://" + UI.Daylight.picture(UI.Daylight.current);
            }
            return image;
        }
        // Wild OS: sized with the window's real scale. Screen.devicePixelRatio
        // is the whole-number Wayland scale (3 at 225%), which made the
        // picture 1.8 times the screen's pixels, held in memory and on the
        // graphics card.
        sourceSize: {
            const ratio = root.pixels && root.pixels.ratio > 0 ? root.pixels.ratio : Screen.devicePixelRatio;
            return Qt.size(Math.ceil(root.width * ratio), Math.ceil(root.height * ratio));
        }
        // The real scale can arrive after the first picture loaded, and the
        // view only reloads when the file changes.
        onSourceSizeChanged: {
            if (currentItem && currentItem.sourceSize !== sourceSize) {
                Qt.callLater(loadImageImmediately);
            }
        }

        wallpaperInterface: root

        Wallpaper.ImageBackend {
            id: imageWallpaper

            // Not using root.configuration.Image to avoid binding loop warnings
            configMap: root.configuration
            usedInConfig: false
            //the oneliner of difference between image and slideshow wallpapers
            renderingMode: (root.pluginName === "org.kde.image") ? Wallpaper.ImageBackend.SingleImage : Wallpaper.ImageBackend.SlideShow
            targetSize: imageView.sourceSize
            slidePaths: root.configuration.SlidePaths
            slideTimer: root.configuration.SlideInterval
            slideshowMode: root.configuration.SlideshowMode
            slideshowFoldersFirst: root.configuration.SlideshowFoldersFirst
            uncheckedSlides: root.configuration.UncheckedSlides

            // Invoked from C++
            function writeImageConfig(newImage: string) {
                configMap.Image = newImage;
            }
        }
    }

    Component.onDestruction: {
        if (root.pluginName === "org.kde.slideshow") {
            root.configuration.writeConfig(); // Save the last position
        }
    }
}
