#pragma once
#include <input.h>

// KWin 6.8 Effect has void pointer callbacks. Keep the consuming bool
// callbacks on a separate input-filter base to avoid the name collision.
template<class Derived>
class PrismPointerFilter : public KWin::InputEventFilter
{
public:
    using KWin::InputEventFilter::InputEventFilter;
    bool pointerButton(KWin::PointerButtonEvent *event) override
    {
        return static_cast<Derived *>(this)->filterPointerButton(event);
    }
    bool pointerMotion(KWin::PointerMotionEvent *event) override
    {
        if constexpr (requires(Derived *d) { d->filterPointerMotion(event); }) {
            return static_cast<Derived *>(this)->filterPointerMotion(event);
        }
        return false;
    }
};
