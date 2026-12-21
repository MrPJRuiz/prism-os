# prismos-coolerd, the system service that owns the cooler. It is Python:
# nothing to build, only files to put in place.
install(DIRECTORY prismos_cooler DESTINATION lib/prismos-cooler
    FILES_MATCHING PATTERN "*.py"
    PATTERN "__pycache__" EXCLUDE
)
install(PROGRAMS data/coolerd data/cooler-picture DESTINATION libexec/prismos)
# The picture the cooler keeps in its own memory, one per screen size
# (tools/render-hold.py).
install(FILES data/hold-240.gif data/hold-320.gif data/hold-640.gif DESTINATION ${CMAKE_INSTALL_DATADIR}/prismos-cooler)
install(FILES data/prismos-coolerd.service DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/system)
install(FILES data/io.prismos.Cooler.service DESTINATION ${CMAKE_INSTALL_DATADIR}/dbus-1/system-services)
install(FILES data/io.prismos.Cooler.conf DESTINATION ${CMAKE_INSTALL_DATADIR}/dbus-1/system.d)
install(FILES data/io.prismos.cooler.policy DESTINATION ${CMAKE_INSTALL_DATADIR}/polkit-1/actions)
install(FILES data/70-prismos-cooler.rules DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/udev/rules.d)
