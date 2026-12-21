// What a part of prismos-session exports: plain C functions, looked up by
// name when the host loads the part's library, so parts in other packages
// build without this package and nothing depends on C++ class layouts.
//
// prismos_part_load runs once, after the library is loaded, with the
// host's one QQmlEngine. The part starts itself there if it should run now
// and watches whatever decides that later (a setting, for instance).
// prismos_part_start and prismos_part_stop are the host's StartPart and
// StopPart over D-Bus; start returns false when the part can't or
// shouldn't run.
//
// A part keeps its own D-Bus names and objects, so programs that call it
// don't know it moved. It must not change application-wide state (name,
// organisation, style) and must name its settings files itself.

#pragma once

class QQmlEngine;

#define PRISMOS_PART_EXPORT extern "C" __attribute__((visibility("default")))

using PrismOSPartLoad = void (*)(QQmlEngine *engine);
using PrismOSPartStart = bool (*)();
using PrismOSPartStop = void (*)();
