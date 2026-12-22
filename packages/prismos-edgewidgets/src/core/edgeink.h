#pragma once

#include <QColor>
#include <QQmlEngine>
#include <QQuickAttachedPropertyPropagator>

// The colours a widget's content is drawn in, set once on the widget's root
// (EdgeWidget.qml) and handed down to every item inside it, inline
// components included, the way Material.foreground is. A card follows the
// light or dark scheme; a bare widget on the wallpaper keeps light ink in
// either, while the tray's copies of the same widgets stay on their plates.
class EdgeInk : public QQuickAttachedPropertyPropagator
{
    Q_OBJECT
    QML_ELEMENT
    QML_ATTACHED(EdgeInk)
    QML_UNCREATABLE("EdgeInk is only available as an attached property.")

    Q_PROPERTY(QColor ink READ ink WRITE setInk NOTIFY inkChanged FINAL)
    Q_PROPERTY(QColor sub READ sub WRITE setSub NOTIFY subChanged FINAL)
    Q_PROPERTY(QColor faint READ faint WRITE setFaint NOTIFY faintChanged FINAL)
    Q_PROPERTY(QColor icon READ icon WRITE setIcon NOTIFY iconChanged FINAL)
    Q_PROPERTY(QColor track READ track WRITE setTrack NOTIFY trackChanged FINAL)
    Q_PROPERTY(QColor accent READ accent WRITE setAccent NOTIFY accentChanged FINAL)
    Q_PROPERTY(QColor warning READ warning WRITE setWarning NOTIFY warningChanged FINAL)
    // True when the content is drawn as on a dark surface, for the few
    // shades worked out by hand (the Graphics widget's deeper accent).
    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY darkChanged FINAL)

public:
    explicit EdgeInk(QObject *parent = nullptr);

    static EdgeInk *qmlAttachedProperties(QObject *object);

    QColor ink() const { return m_values[Ink].value<QColor>(); }
    QColor sub() const { return m_values[Sub].value<QColor>(); }
    QColor faint() const { return m_values[Faint].value<QColor>(); }
    QColor icon() const { return m_values[Icon].value<QColor>(); }
    QColor track() const { return m_values[Track].value<QColor>(); }
    QColor accent() const { return m_values[Accent].value<QColor>(); }
    QColor warning() const { return m_values[Warning].value<QColor>(); }
    bool dark() const { return m_values[Dark].toBool(); }

    void setInk(const QColor &c) { set(Ink, c); }
    void setSub(const QColor &c) { set(Sub, c); }
    void setFaint(const QColor &c) { set(Faint, c); }
    void setIcon(const QColor &c) { set(Icon, c); }
    void setTrack(const QColor &c) { set(Track, c); }
    void setAccent(const QColor &c) { set(Accent, c); }
    void setWarning(const QColor &c) { set(Warning, c); }
    void setDark(bool d) { set(Dark, d); }

Q_SIGNALS:
    void inkChanged();
    void subChanged();
    void faintChanged();
    void iconChanged();
    void trackChanged();
    void accentChanged();
    void warningChanged();
    void darkChanged();

protected:
    void attachedParentChange(QQuickAttachedPropertyPropagator *newParent, QQuickAttachedPropertyPropagator *oldParent) override;

private:
    enum Role { Ink, Sub, Faint, Icon, Track, Accent, Warning, Dark, RoleCount };

    static QVariant fallback(Role role);
    void set(Role role, const QVariant &value);
    void inherit(Role role, const QVariant &value);
    void propagate(Role role);
    void notify(Role role);

    QVariant m_values[RoleCount];
    bool m_explicit[RoleCount] = {};
};
