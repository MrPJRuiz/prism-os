# The Remote Desktop engine, shared by Windows mode's window client
# (prismos-rdp) and the Remote app (prismos-remote): the FreeRDP connection
# and its graphics pipeline, clipboard, sound and drives, reconnecting,
# keyboard layout and input, and the whole-desktop session.
#
# include() it from either package; it adds the static library
# prismos-rdp-engine, with its headers on the include path.

set(PRISMOS_RDP_ENGINE_DIR ${CMAKE_CURRENT_LIST_DIR})

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Network)
find_package(PkgConfig REQUIRED)
# 3.32 is the first FreeRDP that drew RemoteApp windows properly on Prism OS
# hardware; 3.15 drew only the first frame of each window.
pkg_check_modules(FREERDP REQUIRED IMPORTED_TARGET freerdp3>=3.32 freerdp-client3>=3.32 winpr3>=3.32)

add_library(prismos-rdp-engine STATIC
    ${PRISMOS_RDP_ENGINE_DIR}/src/client.cpp ${PRISMOS_RDP_ENGINE_DIR}/src/client.h
    ${PRISMOS_RDP_ENGINE_DIR}/src/clipboard.cpp ${PRISMOS_RDP_ENGINE_DIR}/src/clipboard.h
    ${PRISMOS_RDP_ENGINE_DIR}/src/keymap.cpp ${PRISMOS_RDP_ENGINE_DIR}/src/keymap.h
    ${PRISMOS_RDP_ENGINE_DIR}/src/input.cpp ${PRISMOS_RDP_ENGINE_DIR}/src/input.h
    ${PRISMOS_RDP_ENGINE_DIR}/src/desktop.cpp ${PRISMOS_RDP_ENGINE_DIR}/src/desktop.h
    ${PRISMOS_RDP_ENGINE_DIR}/src/monitors.cpp ${PRISMOS_RDP_ENGINE_DIR}/src/monitors.h
)
set_target_properties(prismos-rdp-engine PROPERTIES AUTOMOC ON POSITION_INDEPENDENT_CODE ON)
target_include_directories(prismos-rdp-engine PUBLIC ${PRISMOS_RDP_ENGINE_DIR}/src)
# Nothing here may lean on API FreeRDP has already marked for removal.
target_compile_definitions(prismos-rdp-engine PUBLIC WITHOUT_FREERDP_3x_DEPRECATED)
target_link_libraries(prismos-rdp-engine PUBLIC Qt6::Gui Qt6::Network PkgConfig::FREERDP)
