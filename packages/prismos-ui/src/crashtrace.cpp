// Gives Prism OS's own apps KDE's crash handler, so a crash leaves the short
// trace Report a problem shows: the functions the app stopped in, never its
// memory (Prism OS's KCrash, build/patches/kcrash). Plasma, KWin and KDE's
// apps already have KCrash loaded and set up their own, so they are left as
// they are.
//
// KCrash is opened at run time rather than linked: PrismOS.UI is a QML
// plugin that KDE programs load too, and their own KCrash set-up must stay
// the only one.

#include <QCoreApplication>
#include <QtGlobal>

#include <dlfcn.h>

namespace {

constexpr auto kLibrary = "libKF6Crash.so.6";

void installCrashTrace()
{
    if (!QCoreApplication::instance() || qEnvironmentVariableIsSet("KCRASH_AUTO_RESTARTED"))
        return;
    if (void *loaded = dlopen(kLibrary, RTLD_NOW | RTLD_NOLOAD)) {
        dlclose(loaded);
        return;
    }
    void *kcrash = dlopen(kLibrary, RTLD_NOW | RTLD_LOCAL);
    if (!kcrash)
        return;
    // KCrash::initialize(), from the library's stable C++ ABI.
    auto initialize = reinterpret_cast<void (*)()>(dlsym(kcrash, "_ZN6KCrash10initializeEv"));
    if (initialize)
        initialize();
}

}

// Runs when the plugin is loaded, after the application object exists.
Q_COREAPP_STARTUP_FUNCTION(installCrashTrace)
