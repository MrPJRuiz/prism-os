#pragma once

#include <KIO/TransferJob>
#include <KJob>
#include <QBuffer>
#include <QByteArray>
#include <QImage>
#include <QImageReader>
#include <QList>
#include <QObject>
#include <QPainter>
#include <QPainterPath>
#include <QRegularExpression>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QUrl>

#include <algorithm>
#include <functional>
#include <memory>

// The picture for a shortcut to a web page. KIO's own favicon job only ever
// gives a 16 px one, which is lost on the desktop, so this asks the site's
// front page which icons it has and takes one big enough to fill the
// shortcut. Sites with only a small icon get it drawn on a page, as Windows
// does.
namespace SiteIcon
{
constexpr int side = 256;
// Anything smaller goes on a page rather than being blown up to fill.
constexpr int smallest = 48;

struct Candidate {
    QUrl url;
    int size = 0;
};

inline QString attribute(const QString &tag, const QString &name)
{
    const QRegularExpression pattern(QStringLiteral("\\s%1\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))").arg(name), QRegularExpression::CaseInsensitiveOption);
    const QRegularExpressionMatch match = pattern.match(tag);
    QString value = match.captured(1) + match.captured(2) + match.captured(3);
    return value.replace(QLatin1String("&amp;"), QLatin1String("&")).trimmed();
}

// The icons a page names, best first: the smallest that still fills the
// shortcut at any size, then the largest of the rest.
inline QList<Candidate> candidates(const QByteArray &html, const QUrl &page)
{
    QList<Candidate> list;
    static const QRegularExpression links(QStringLiteral("<link\\s[^>]*>"), QRegularExpression::CaseInsensitiveOption);
    static const QRegularExpression size(QStringLiteral("^(\\d{1,4})x\\d{1,4}$"), QRegularExpression::CaseInsensitiveOption);
    const QString text = QString::fromUtf8(html);
    for (auto it = links.globalMatch(text); it.hasNext();) {
        const QString tag = it.next().captured();
        const QStringList rel = attribute(tag, QStringLiteral("rel")).toLower().split(QLatin1Char(' '), Qt::SkipEmptyParts);
        const bool touch = rel.contains(QLatin1String("apple-touch-icon")) || rel.contains(QLatin1String("apple-touch-icon-precomposed"));
        if (!touch && !rel.contains(QLatin1String("icon"))) {
            continue;
        }
        const QString href = attribute(tag, QStringLiteral("href"));
        const QUrl url = page.resolved(QUrl(href));
        // Never from https down to http, as in a browser.
        if (href.isEmpty() || url.host().isEmpty() || (url.scheme() != QLatin1String("https") && (url.scheme() != QLatin1String("http") || page.scheme() == QLatin1String("https")))) {
            continue;
        }
        if (url.path().endsWith(QLatin1String(".svg"), Qt::CaseInsensitive) || attribute(tag, QStringLiteral("type")).contains(QLatin1String("svg"), Qt::CaseInsensitive)) {
            continue;
        }
        // Apple's are 180 px unless they say otherwise.
        Candidate found{url, touch ? 180 : 0};
        const QStringList sizes = attribute(tag, QStringLiteral("sizes")).split(QLatin1Char(' '), Qt::SkipEmptyParts);
        for (const QString &each : sizes) {
            found.size = std::max(found.size == 180 && touch ? 0 : found.size, size.match(each).captured(1).toInt());
        }
        list.append(found);
    }
    std::stable_sort(list.begin(), list.end(), [](const Candidate &a, const Candidate &b) {
        const bool fillsA = a.size >= 128;
        const bool fillsB = b.size >= 128;
        return fillsA != fillsB ? fillsA : fillsA ? a.size < b.size : a.size > b.size;
    });
    return list;
}

// The largest picture in the file, or none for what is not a plain picture
// of a sensible size: this comes from a stranger's server.
inline QImage decode(const QByteArray &data)
{
    static const QList<QByteArray> formats{"png", "ico", "jpeg", "gif", "webp", "bmp"};
    QBuffer buffer;
    buffer.setData(data);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer);
    reader.setDecideFormatFromContent(true);
    if (!reader.canRead() || !formats.contains(reader.format())) {
        return {};
    }
    const bool frames = reader.format() == "ico";
    QImage best;
    for (int i = 0; i < (frames ? std::min(reader.imageCount(), 32) : 1); ++i) {
        if (frames && !reader.jumpToImage(i)) {
            break;
        }
        const QSize size = reader.size();
        if (!size.isValid() || size.width() > 2048 || size.height() > 2048) {
            continue;
        }
        const QImage image = reader.read();
        if (!image.isNull() && image.width() > best.width()) {
            best = image;
        }
    }
    return best;
}

// The finished picture: the icon by itself, or on a page when it is small.
inline QImage draw(const QImage &icon)
{
    QImage out(side, side, QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    QPainter painter(&out);
    painter.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
    int room = side;
    if (std::max(icon.width(), icon.height()) < smallest) {
        // White in the dark theme too: a site's icon is drawn for a light
        // tab as often as not.
        const QRectF page(28, 4, 200, 248);
        constexpr qreal fold = 56;
        QPainterPath sheet;
        sheet.moveTo(page.left() + 20, page.top());
        sheet.lineTo(page.right() - fold, page.top());
        sheet.lineTo(page.right(), page.top() + fold);
        sheet.lineTo(page.right(), page.bottom() - 20);
        sheet.quadTo(page.bottomRight(), QPointF(page.right() - 20, page.bottom()));
        sheet.lineTo(page.left() + 20, page.bottom());
        sheet.quadTo(page.bottomLeft(), QPointF(page.left(), page.bottom() - 20));
        sheet.lineTo(page.left(), page.top() + 20);
        sheet.quadTo(page.topLeft(), QPointF(page.left() + 20, page.top()));
        painter.setPen(QPen(QColor(0xb4, 0xba, 0xc4), 6));
        painter.setBrush(QColor(0xfb, 0xfc, 0xfd));
        painter.drawPath(sheet);
        QPainterPath corner;
        corner.moveTo(page.right() - fold, page.top());
        corner.lineTo(page.right() - fold, page.top() + fold - 14);
        corner.quadTo(QPointF(page.right() - fold, page.top() + fold), QPointF(page.right() - fold + 14, page.top() + fold));
        corner.lineTo(page.right(), page.top() + fold);
        corner.closeSubpath();
        painter.setBrush(QColor(0xdd, 0xe1, 0xe7));
        painter.drawPath(corner);
        room = 128;
    }
    const QSize fitted = icon.size().scaled(room, room, Qt::KeepAspectRatio);
    // Below the fold on a page, in the middle otherwise.
    const int middle = room == side ? side / 2 : 148;
    const QRect where(QPoint((side - fitted.width()) / 2, middle - fitted.height() / 2), fitted);
    // One filled to its corners, as those made for phones are, gets them
    // rounded like the app icons around it.
    const auto solid = [&icon](int x, int y) {
        return icon.pixelColor(x, y).alpha() > 250;
    };
    if (room == side && solid(0, 0) && solid(icon.width() - 1, 0) && solid(0, icon.height() - 1) && solid(icon.width() - 1, icon.height() - 1)) {
        QPainterPath rounded;
        rounded.addRoundedRect(where, 44, 44);
        painter.setClipPath(rounded);
    }
    painter.drawImage(where, icon);
    return out;
}

// Reads at most this much of an address and gives what came, nothing on an
// error. No cookies and no sign-in: nobody has opened this page here.
inline void read(const QUrl &url, qsizetype limit, bool partial, QObject *owner, const std::function<void(const QByteArray &, const QUrl &)> &done)
{
    auto *job = KIO::get(url, KIO::NoReload, KIO::HideProgressInfo);
    job->addMetaData({{QStringLiteral("cookies"), QStringLiteral("none")}, {QStringLiteral("no-www-auth"), QStringLiteral("true")},
                      {QStringLiteral("ssl_no_client_cert"), QStringLiteral("true")}, {QStringLiteral("ssl_no_ui"), QStringLiteral("true")},
                      {QStringLiteral("errorPage"), QStringLiteral("false")}});
    job->setUiDelegate(nullptr);
    struct State {
        QByteArray data;
        bool over = false;
    };
    auto state = std::make_shared<State>();
    // A server that answers and then says nothing must not hold this open.
    QTimer::singleShot(20000, job, [job] {
        job->kill(KJob::EmitResult);
    });
    QObject::connect(job, &KIO::TransferJob::data, owner, [job, state, limit](KIO::Job *, const QByteArray &data) {
        if (state->over) {
            return;
        }
        state->data += data;
        if (state->data.size() > limit) {
            state->over = true;
            // Not from inside its own signal.
            QTimer::singleShot(0, job, [job] {
                job->kill(KJob::EmitResult);
            });
        }
    });
    QObject::connect(job, &KJob::result, owner, [job, state, partial, done] {
        const bool good = state->over ? partial : !job->error();
        done(good ? state->data : QByteArray(), job->url());
    });
}

// Looks for the site's icon and gives the finished picture, or a null one.
// Only ever called for a shortcut the person has just made, never for one
// that is merely there to be seen.
class Finder : public QObject
{
public:
    Finder(const QUrl &link, const std::function<void(const QImage &)> &done)
        : m_done(done)
    {
        // The front page, not the link itself: opening that a second time
        // could sign someone out or use up a link that works once.
        m_site = link.adjusted(QUrl::RemoveUserInfo | QUrl::RemovePath | QUrl::RemoveQuery | QUrl::RemoveFragment);
        m_site.setPath(QStringLiteral("/"));
        read(m_site, 512 * 1024, true, this, [this](const QByteArray &html, const QUrl &page) {
            for (const Candidate &candidate : candidates(html, page)) {
                if (m_next.size() < 3 && !m_next.contains(candidate.url)) {
                    m_next.append(candidate.url);
                }
            }
            const QUrl usual = m_site.resolved(QUrl(QStringLiteral("/favicon.ico")));
            if (!m_next.contains(usual)) {
                m_next.append(usual);
            }
            tryNext();
        });
    }

private:
    void tryNext()
    {
        if (m_next.isEmpty() || m_best.width() >= smallest) {
            m_done(m_best.isNull() ? QImage() : draw(m_best));
            deleteLater();
            return;
        }
        read(m_next.takeFirst(), 1024 * 1024, false, this, [this](const QByteArray &data, const QUrl &) {
            const QImage image = decode(data);
            if (image.width() > m_best.width()) {
                m_best = image;
            }
            tryNext();
        });
    }

    std::function<void(const QImage &)> m_done;
    QUrl m_site;
    QList<QUrl> m_next;
    QImage m_best;
};
}
