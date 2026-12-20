/*
    SPDX-FileCopyrightText: 2013 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2014 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Kai Uwe Broulik <kde@privat.broulik.de>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtCore as Core
import "PrismScene.js" as Prism
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.wallpapers.image as Wallpaper
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root
    readonly property bool prismActive: root.pluginName === "org.kde.image"
        && /^(file:\/\/)?\/usr\/share\/wallpapers\/WildOS\/?$/.test(String(root.configuration.Image))
    property string prismImage: ""
    Core.Settings {
        id: online
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericConfigLocation) + "/prism-online.ini"
    }
    property var request: null
    function allowed() {
        online.sync();
        return root.prismActive && String(online.value("localWeather", false)) === "true";
    }
    function fetchJson(url, done) {
        const xhr = new XMLHttpRequest();
        request = xhr;
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || request !== xhr) return;
            request = null;
            if (!allowed() || xhr.status !== 200) return;
            try { done(JSON.parse(xhr.responseText)); } catch (e) { /* Keep the last valid report. */ }
        };
        xhr.open("GET", url);
        xhr.send();
    }
    function updateWeather() {
        reports.sync();
        const now = Date.now();
        const enabled = allowed();
        const local = enabled ? reports.value("local", "") : "";
        const file = Prism.scene(now, local && now - Number(local.split("|")[0]) < 5400000
            ? [local] : [reports.value("topbar", ""), reports.value("widget", "")]);
        root.prismImage = "file:///usr/share/wallpapers/PrismCity/" + file;
        if (!enabled) {
            if (request) request.abort();
            request = null;
            if (reports.value("local", "") || reports.value("attempt", "")) {
                reports.setValue("local", "");
                reports.setValue("attempt", "");
                reports.sync();
            }
            return;
        }
        const age = now - Number(reports.value("attempt", 0));
        if (age >= 0 && age < 1800000) return;
        if (request) request.abort();
        reports.setValue("attempt", String(now));
        reports.sync();
        fetchJson("https://ipwho.is/?fields=success,latitude,longitude", pos => {
            if (!pos.success || !Number.isFinite(pos.latitude) || !Number.isFinite(pos.longitude)
                || Math.abs(pos.latitude) > 90 || Math.abs(pos.longitude) > 180) return;
            fetchJson("https://api.open-meteo.com/v1/forecast?latitude=" + pos.latitude.toFixed(1)
                + "&longitude=" + pos.longitude.toFixed(1) + "&current=weather_code,wind_speed_10m", data => {
                const code = data.current.weather_code;
                const wind = data.current.wind_speed_10m;
                if (!Number.isFinite(code) || !Number.isFinite(wind)) return;
                const icon = (code >= 71 && code <= 77) || code === 85 || code === 86 ? "snow"
                    : code >= 51 ? "rain" : "clear";
                reports.setValue("local", Date.now() + "|" + icon + "|" + wind);
                reports.sync();
                updateWeather();
            });
        });
    }
    Core.Settings {
        id: reports
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericCacheLocation) + "/prism-weather.ini"
    }
    Timer {
        interval: 60000
        running: root.prismActive
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateWeather()
    }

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

    ImageStackView {
        id: imageView
        anchors.fill: parent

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
            return root.prismActive && root.prismImage ? root.prismImage : root.configuration.Image;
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
