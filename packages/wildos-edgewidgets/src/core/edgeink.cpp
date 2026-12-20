#include "edgeink.h"

// Only seen by an item outside every widget, or for the moment before an
// item is parented: the dark scheme's values.
QVariant EdgeInk::fallback(Role role)
{
    switch (role) {
    case Ink:
        return QColor(Qt::white);
    case Sub:
        return QColor::fromRgbF(1, 1, 1, 0.786);
    case Faint:
        return QColor::fromRgbF(1, 1, 1, 0.545);
    case Icon:
        return QColor::fromRgbF(238 / 255.0, 241 / 255.0, 248 / 255.0, 0.75);
    case Track:
        return QColor::fromRgbF(1, 1, 1, 0.12);
    case Accent:
        return QColor(QStringLiteral("#8fb4ff"));
    case Warning:
        return QColor(QStringLiteral("#f2c46b"));
    default:
        return true;
    }
}

EdgeInk::EdgeInk(QObject *parent)
    : QQuickAttachedPropertyPropagator(parent)
{
    for (int role = 0; role < RoleCount; ++role) {
        m_values[role] = fallback(Role(role));
    }
    initialize();
}

EdgeInk *EdgeInk::qmlAttachedProperties(QObject *object)
{
    return new EdgeInk(object);
}

void EdgeInk::set(Role role, const QVariant &value)
{
    m_explicit[role] = true;
    if (m_values[role] == value) {
        return;
    }
    m_values[role] = value;
    propagate(role);
    notify(role);
}

void EdgeInk::inherit(Role role, const QVariant &value)
{
    if (m_explicit[role] || m_values[role] == value) {
        return;
    }
    m_values[role] = value;
    propagate(role);
    notify(role);
}

void EdgeInk::propagate(Role role)
{
    const auto children = attachedChildren();
    for (QQuickAttachedPropertyPropagator *child : children) {
        if (auto *ink = qobject_cast<EdgeInk *>(child)) {
            ink->inherit(role, m_values[role]);
        }
    }
}

void EdgeInk::attachedParentChange(QQuickAttachedPropertyPropagator *newParent, QQuickAttachedPropertyPropagator *oldParent)
{
    Q_UNUSED(oldParent);
    if (auto *parent = qobject_cast<EdgeInk *>(newParent)) {
        for (int role = 0; role < RoleCount; ++role) {
            inherit(Role(role), parent->m_values[role]);
        }
    }
}

void EdgeInk::notify(Role role)
{
    switch (role) {
    case Ink:
        Q_EMIT inkChanged();
        break;
    case Sub:
        Q_EMIT subChanged();
        break;
    case Faint:
        Q_EMIT faintChanged();
        break;
    case Icon:
        Q_EMIT iconChanged();
        break;
    case Track:
        Q_EMIT trackChanged();
        break;
    case Accent:
        Q_EMIT accentChanged();
        break;
    case Warning:
        Q_EMIT warningChanged();
        break;
    default:
        Q_EMIT darkChanged();
        break;
    }
}
