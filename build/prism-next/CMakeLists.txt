# Build the backends embedded in Plasma 6.8 applets as independent QML modules.
# The corresponding private QML imports disappeared in 6.8.
cmake_minimum_required(VERSION 3.25)
project(PrismApplets LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
find_package(ECM 6.33 REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(ECMQtDeclareLoggingCategory)
find_package(Qt6 6.12.1 REQUIRED COMPONENTS Core Gui Widgets DBus Qml Quick)
qt_standard_project_setup(REQUIRES 6.12)
find_package(KF6 6.33 REQUIRED COMPONENTS Solid I18n CoreAddons Service KIO JobWidgets Notifications Config GlobalAccel XmlGui WindowSystem)
foreach(dep Plasma PlasmaActivities PlasmaActivitiesStats KSysGuard LibNotificationManager)
    find_package(${dep} REQUIRED)
endforeach()

function(prism_backend target uri dir)
    file(GLOB files "${dir}/*.cpp" "${dir}/*.h" "${dir}/actions/*.cpp" "${dir}/actions/*.h")
    if(NOT files)
        message(FATAL_ERROR "Missing Plasma sources in ${dir}")
    endif()
    string(REPLACE "." "/" path "${uri}")
    qt_add_qml_module(${target} URI ${uri} OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/${path}"
        PLUGIN_TARGET ${target} SOURCES ${files})
    target_include_directories(${target} PRIVATE "${dir}" "${CMAKE_BINARY_DIR}")
    target_link_libraries(${target} PRIVATE Qt6::Quick Qt6::Widgets Qt6::DBus KF6::I18n KF6::Service
        KF6::CoreAddons KF6::KIOCore KF6::KIOGui KF6::Notifications KSysGuard::ProcessCore)
    install(TARGETS ${target} LIBRARY DESTINATION ${QT6_INSTALL_QML}/${path})
    install(FILES ${CMAKE_BINARY_DIR}/qml/${path}/qmldir DESTINATION ${QT6_INSTALL_QML}/${path})
endfunction()

prism_backend(prismtasks Prism.Tasks "${SOURCES}/plasma-desktop/applets/taskmanager")
target_link_libraries(prismtasks PRIVATE Plasma::Activities Plasma::ActivitiesStats KF6::ConfigGui
    KF6::GlobalAccel KF6::KIOFileWidgets KF6::XmlGui KF6::WindowSystem PW::LibNotificationManager)
kconfig_add_kcfg_files(prismtasks "${SOURCES}/plasma-desktop/kcms/recentFiles/kactivitymanagerd_plugins_settings.kcfgc")
ecm_qt_declare_logging_category(prismtasks HEADER log_settings.h IDENTIFIER TASKMANAGER_DEBUG CATEGORY_NAME org.kde.plasma.taskmanager)
target_compile_definitions(prismtasks PRIVATE TRANSLATION_DOMAIN="plasma_applet_org.kde.plasma.taskmanager")

prism_backend(prismdevices Prism.Devices "${SOURCES}/plasma-workspace/applets/devicenotifier")
target_link_libraries(prismdevices PRIVATE Plasma::Plasma KF6::Solid KF6::JobWidgets)
ecm_qt_declare_logging_category(prismdevices HEADER devicenotifier_debug.h IDENTIFIER "APPLETS::DEVICENOTIFIER" CATEGORY_NAME org.kde.applets.devicenotifier)
target_compile_definitions(prismdevices PRIVATE TRANSLATION_DOMAIN="plasma_applet_org.kde.plasma.devicenotifier")
