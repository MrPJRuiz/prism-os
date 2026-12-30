# PrismOS.ScreenSavers: the savers themselves and what they read, shared by
# the screen saver in KWin (../effect) and the previews in Settings.
find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Qml Quick DBus ShaderTools)
find_package(KF6Config REQUIRED)

set_source_files_properties(Savers.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# Imported by file from the savers that use it, not as a type of the module:
# listed in qmldir, Qt looks for it on disk beside the qmldir.
set_source_files_properties(Palettes.js PROPERTIES QT_QML_SKIP_QMLDIR_ENTRY TRUE)

qt_add_qml_module(prismosscreensavers
    URI PrismOS.ScreenSavers
    VERSION 1.0
    PLUGIN_TARGET prismosscreensavers
    OUTPUT_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/PrismOS/ScreenSavers
    SOURCES
        settings.cpp settings.h
        temperatures.cpp temperatures.h
        pictures.cpp pictures.h
    QML_FILES
        Savers.qml
        Saver.qml
        SaverBase.qml
        SaverClock.qml
        Palettes.js
        BlobsSaver.qml
        AuroraSaver.qml
        MistSaver.qml
        HiveSaver.qml
        WarpSaver.qml
        MatrixSaver.qml
        StillLightSaver.qml
        PrismSaver.qml
        PhotoSaver.qml
        WallpapersSaver.qml
        PicturesSaver.qml
        BlankSaver.qml
)

# Integer hashing (warp, matrix) needs GLSL 1.30 or later. A compatibility
# profile context, which is what KWin and Settings get on NVIDIA, only asks
# for 140, 130 or 120 and draws nothing if none is baked, so 130 and 140 are
# here as well as the core and ES versions. Nothing here runs on Direct3D or
# Metal.
qt_add_shaders(prismosscreensavers "prismosscreensavers-shaders"
    PREFIX /qt/qml/PrismOS/ScreenSavers
    GLSL "130,140,150,300es,330"
    NOHLSL
    NOMSL
    FILES
        shaders/blobs.frag
        shaders/hive.frag
        shaders/warp.frag
        shaders/matrix.frag
)

target_link_libraries(prismosscreensavers PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::DBus KF6::ConfigCore)

install(FILES MidnightRefraction.mp4 MidnightPreview.mp4 MidnightRefraction.jpg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/prismos/screensavers)

set(SAVERS_QML_DIR ${QT6_INSTALL_QML}/PrismOS/ScreenSavers)
install(TARGETS prismosscreensavers LIBRARY DESTINATION ${SAVERS_QML_DIR})
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/PrismOS/ScreenSavers/qmldir DESTINATION ${SAVERS_QML_DIR})
