cmake_minimum_required(VERSION 3.25)
project(prismos-overlays VERSION 0.1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
include(GNUInstallDirs)

find_package(ECM REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Widgets DBus Qml Quick QuickControls2 WaylandClient)
find_package(KF6WindowSystem REQUIRED)
find_package(KF6GuiAddons REQUIRED)
find_package(KF6DBusAddons REQUIRED)
find_package(KF6Config REQUIRED)
find_package(LayerShellQt REQUIRED)
find_package(PlasmaWaylandProtocols REQUIRED)
find_package(WaylandScanner REQUIRED)
find_package(Wayland REQUIRED COMPONENTS Client)
find_package(Python3 REQUIRED COMPONENTS Interpreter)

qt_standard_project_setup(REQUIRES 6.8)

# The pieces both the shell (toasts, on-screen displays) and the apps below
# need: placing a window on a screen edge above everything, and the state of
# Caps Lock and Num Lock.
qt_add_qml_module(prismosoverlays
    URI org.prismos.overlays
    VERSION 1.0
    PLUGIN_TARGET prismosoverlays
    NO_PLUGIN_OPTIONAL
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/org/prismos/overlays
    SOURCES
        plugin/overlayplacement.cpp plugin/overlayplacement.h
        plugin/maindisplay.cpp plugin/maindisplay.h
        plugin/keystate.cpp plugin/keystate.h
        plugin/mediakeys.cpp plugin/mediakeys.h
)
qt6_generate_wayland_protocol_client_sources(prismosoverlays FILES
    ${PLASMA_WAYLAND_PROTOCOLS_DIR}/kde-output-order-v1.xml
    ${PLASMA_WAYLAND_PROTOCOLS_DIR}/keystate.xml
)
target_include_directories(prismosoverlays PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/plugin ${CMAKE_CURRENT_BINARY_DIR})
target_link_libraries(prismosoverlays PRIVATE
    Qt6::Gui Qt6::DBus Qt6::Qml Qt6::Quick Qt6::WaylandClient Wayland::Client
    KF6::WindowSystem KF6::GuiAddons KF6::ConfigCore LayerShellQt::Interface
)
set(OVERLAYS_QML_DIR ${QT6_INSTALL_QML}/org/prismos/overlays)
install(TARGETS prismosoverlays LIBRARY DESTINATION ${OVERLAYS_QML_DIR})
install(FILES
    ${CMAKE_BINARY_DIR}/qml/org/prismos/overlays/qmldir
    ${CMAKE_BINARY_DIR}/qml/org/prismos/overlays/prismosoverlays.qmltypes
    DESTINATION ${OVERLAYS_QML_DIR})

# Ctrl+V on behalf of the clipboard and emoji panel, through KWin's fake
# input.
add_library(prismosoverlays-wayland STATIC common/fakekeyboard.cpp common/fakekeyboard.h)
qt6_generate_wayland_protocol_client_sources(prismosoverlays-wayland FILES
    ${PLASMA_WAYLAND_PROTOCOLS_DIR}/fake-input.xml
)
target_include_directories(prismosoverlays-wayland PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/common ${CMAKE_CURRENT_BINARY_DIR})
target_link_libraries(prismosoverlays-wayland PUBLIC Qt6::Gui Qt6::WaylandClient Wayland::Client)
set_target_properties(prismosoverlays-wayland PROPERTIES POSITION_INDEPENDENT_CODE ON)

# Win+V and Win+full stop.
add_custom_command(
    OUTPUT ${CMAKE_CURRENT_BINARY_DIR}/emoji.json
    COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/tools/make-emoji.py
        /usr/share/unicode/emoji/emoji-test.txt
        /usr/share/unicode/cldr/common/annotations/en.xml
        /usr/share/unicode/cldr/common/annotationsDerived/en.xml
        ${CMAKE_CURRENT_BINARY_DIR}/emoji.json
    DEPENDS tools/make-emoji.py
    COMMENT "Building the emoji list from Unicode and CLDR data")

# The clipboard panel is a library: prismos-clipboard runs it on its own,
# and prismos-session loads it as a part beside the other helpers, so the
# two share one Qt Quick engine and its memory.
qt_add_library(prismos-clipboard-core SHARED clipboard/clipboardcore.cpp clipboard/clipboardcore.h)
file(GLOB CLIPBOARD_QML RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} clipboard/qml/*.qml)
foreach(file ${CLIPBOARD_QML})
    get_filename_component(name ${file} NAME)
    set_source_files_properties(${file} PROPERTIES QT_RESOURCE_ALIAS ${name})
endforeach()
qt_add_qml_module(prismos-clipboard-core
    URI PrismOS.Clipboard
    NO_PLUGIN
    QML_FILES ${CLIPBOARD_QML}
    SOURCES
        clipboard/panelapp.cpp clipboard/panelapp.h
        clipboard/secretwiper.cpp clipboard/secretwiper.h
        clipboard/linkedclipboard.cpp clipboard/linkedclipboard.h
        clipboard/pins.cpp clipboard/pins.h
        clipboard/emojimodel.cpp clipboard/emojimodel.h
)
set_source_files_properties(${CMAKE_CURRENT_BINARY_DIR}/emoji.json PROPERTIES QT_RESOURCE_ALIAS emoji.json)
qt_add_resources(prismos-clipboard-core emojidata PREFIX /prismos FILES ${CMAKE_CURRENT_BINARY_DIR}/emoji.json)
target_compile_definitions(prismos-clipboard-core PRIVATE PRISMOS_BUILD_CLIPBOARD)
target_include_directories(prismos-clipboard-core PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/clipboard)
target_link_libraries(prismos-clipboard-core PUBLIC
    Qt6::Widgets Qt6::DBus Qt6::Qml Qt6::Quick Qt6::QuickControls2
    KF6::DBusAddons KF6::GuiAddons KF6::ConfigCore KF6::WindowSystem
    prismosoverlays-wayland
)
# A private library, beside its two users only.
set(PRISMOS_PRIVATE_LIBDIR ${CMAKE_INSTALL_LIBDIR}/prismos)
set(PRISMOS_SESSION_PARTS_DIR ${CMAKE_INSTALL_LIBDIR}/prismos-session)
install(TARGETS prismos-clipboard-core LIBRARY DESTINATION ${PRISMOS_PRIVATE_LIBDIR} NAMELINK_SKIP)

qt_add_executable(prismos-clipboard clipboard/main.cpp)
target_link_libraries(prismos-clipboard PRIVATE prismos-clipboard-core)
set_target_properties(prismos-clipboard PROPERTIES INSTALL_RPATH ${CMAKE_INSTALL_FULL_LIBDIR}/prismos)

add_library(prismos-session-clipboard MODULE clipboard/part.cpp)
target_link_libraries(prismos-session-clipboard PRIVATE prismos-clipboard-core)
set_target_properties(prismos-session-clipboard PROPERTIES
    OUTPUT_NAME clipboard PREFIX "" AUTOMOC ON
    INSTALL_RPATH ${CMAKE_INSTALL_FULL_LIBDIR}/prismos)
install(TARGETS prismos-session-clipboard LIBRARY DESTINATION ${PRISMOS_SESSION_PARTS_DIR})

install(TARGETS prismos-clipboard RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES
    data/org.prismos.clipboard.desktop
    DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/klipperrc DESTINATION ${CMAKE_INSTALL_SYSCONFDIR}/xdg)
# Plasma reads the on-screen display from its shell package only; this shim
# there loads the Prism OS one from the look-and-feel package.
install(FILES shell-osd/Osd.qml DESTINATION ${CMAKE_INSTALL_DATADIR}/plasma/shells/org.kde.plasma.desktop/contents/osd)

option(PRISMOS_OVERLAYS_TESTS "Build the linked clipboard test helper" OFF)
if(PRISMOS_OVERLAYS_TESTS)
    qt_add_executable(copier tests/copier.cpp)
    target_link_libraries(copier PRIVATE Qt6::Gui KF6::GuiAddons)
endif()

# Translations: i18n/<package>_<lang>.ts, compiled to .qm and loaded by
# PrismOS.UI for the language chosen in Settings.
find_package(Qt6 REQUIRED COMPONENTS LinguistTools)
file(GLOB TS_FILES ${CMAKE_CURRENT_SOURCE_DIR}/i18n/*.ts)
set(QM_FILES)
foreach(ts ${TS_FILES})
    get_filename_component(name ${ts} NAME_WE)
    set(qm ${CMAKE_CURRENT_BINARY_DIR}/i18n/${name}.qm)
    add_custom_command(OUTPUT ${qm}
        COMMAND ${CMAKE_COMMAND} -E make_directory ${CMAKE_CURRENT_BINARY_DIR}/i18n
        COMMAND Qt6::lrelease -silent ${ts} -qm ${qm}
        DEPENDS ${ts} VERBATIM)
    list(APPEND QM_FILES ${qm})
endforeach()
add_custom_target(translations ALL DEPENDS ${QM_FILES})
install(FILES ${QM_FILES} DESTINATION ${CMAKE_INSTALL_DATADIR}/prismos/translations)
