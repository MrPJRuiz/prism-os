# Num Lock remembered across restarts, in KWin, which owns the keyboard
# state. Built against the exact KWin it runs in, like slow keys.
find_package(ECM 6.0 REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${ECM_FIND_MODULE_DIR})
find_package(Qt6 6.8 REQUIRED COMPONENTS Core DBus)
find_package(KWin 6.3 REQUIRED)
find_package(KF6 6.10 REQUIRED COMPONENTS Config)

add_library(prismos_numlock MODULE main.cpp numlock.cpp numlock.h memory.cpp memory.h)
# keyboard_input.h, which hands out KWin's keyboard state, includes a header
# kwin-dev does not install; kwin-6.3.6 has it as Debian's 6.3.6 patches
# leave it.
target_include_directories(prismos_numlock PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/kwin-6.3.6)
set_target_properties(prismos_numlock PROPERTIES AUTOMOC ON PREFIX "")
target_link_libraries(prismos_numlock PRIVATE KWin::kwin KF6::ConfigCore Qt6::Core Qt6::DBus)

install(TARGETS prismos_numlock LIBRARY DESTINATION ${QT6_INSTALL_PLUGINS}/kwin/plugins)
