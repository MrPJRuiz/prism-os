cmake_minimum_required(VERSION 3.21)
project(prismos-installer-qml LANGUAGES CXX)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Qml QuickWidgets Widgets)
qt_standard_project_setup(REQUIRES 6.5)
include(GNUInstallDirs)

# The installer pages are loaded by Calamares, one QML engine per page. This
# module is what they share (see installer.h).
qt_add_qml_module(prismosinstaller
    URI PrismOS.Installer
    VERSION 1.0
    PLUGIN_TARGET prismosinstaller
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/PrismOS/Installer
    SOURCES
        installer.h installer.cpp
        language.h language.cpp
)

# Widgets for the licence's save dialog, and QuickWidgets for the views the
# pages are in: Calamares has both loaded already.
target_link_libraries(prismosinstaller PRIVATE Qt6::Gui Qt6::QuickWidgets Qt6::Widgets)

set(PRISMOS_QML_DIR "${CMAKE_INSTALL_LIBDIR}/qt6/qml/PrismOS/Installer")
install(TARGETS prismosinstaller LIBRARY DESTINATION ${PRISMOS_QML_DIR})
install(FILES ${CMAKE_BINARY_DIR}/PrismOS/Installer/qmldir DESTINATION ${PRISMOS_QML_DIR})

# Translations: ../i18n/prismos-installer_<lang>.ts, compiled to
# calamares-prismos_<lang>.qm beside the branding, where Calamares looks for
# them. English has one too, for the Calamares strings Prism OS rewords.
find_package(Qt6 REQUIRED COMPONENTS LinguistTools)
find_package(Python3 REQUIRED COMPONENTS Interpreter)
set(PKG_DIR ${CMAKE_CURRENT_SOURCE_DIR}/..)
file(GLOB TS_FILES ${PKG_DIR}/i18n/*.ts)
set(QM_FILES)
foreach(ts ${PKG_DIR}/strings/en.ts ${TS_FILES})
    get_filename_component(lang ${ts} NAME_WE)
    string(REPLACE "prismos-installer_" "" lang ${lang})
    set(qm ${CMAKE_CURRENT_BINARY_DIR}/i18n/calamares-prismos_${lang}.qm)
    add_custom_command(OUTPUT ${qm}
        COMMAND ${CMAKE_COMMAND} -E make_directory ${CMAKE_CURRENT_BINARY_DIR}/i18n
        COMMAND Qt6::lrelease -silent ${ts} -qm ${qm}
        DEPENDS ${ts} VERBATIM)
    list(APPEND QM_FILES ${qm})
endforeach()
# The Python jobs' texts and the launcher's names are not read by Qt.
set(LAUNCHER ${CMAKE_CURRENT_BINARY_DIR}/other/install-prismos.desktop)
add_custom_command(OUTPUT ${LAUNCHER}
    COMMAND Python3::Interpreter ${PKG_DIR}/tools/build-translations.py
            ${PKG_DIR}/i18n ${PKG_DIR}/files/install-prismos.desktop ${CMAKE_CURRENT_BINARY_DIR}/other
    DEPENDS ${TS_FILES} ${PKG_DIR}/tools/build-translations.py ${PKG_DIR}/files/install-prismos.desktop VERBATIM)
add_custom_target(translations ALL DEPENDS ${QM_FILES} ${LAUNCHER})
install(FILES ${QM_FILES} DESTINATION ${CMAKE_INSTALL_FULL_SYSCONFDIR}/calamares/branding/prismos/lang)
install(DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/other/locale DESTINATION ${CMAKE_INSTALL_DATADIR})
install(FILES ${LAUNCHER} DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
