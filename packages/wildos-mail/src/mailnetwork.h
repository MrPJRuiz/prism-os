#pragma once

#include <QNetworkAccessManager>
#include <QNetworkRequest>

// Every web request Mail makes goes through this, for a bug in Qt 6.8:
// when a site redirects too often, or from https to http, over HTTP/2,
// Qt gives up on the reply and deletes it but keeps the stream open, and
// the redirect's own body arriving a moment later is written into the
// deleted reply, which took Mail down. HTTP/1.1 closes the connection on
// the same error, so requests Qt follows redirects for stay on it; one
// that handles redirects itself can still use HTTP/2.
class MailNetwork : public QNetworkAccessManager
{
public:
    using QNetworkAccessManager::QNetworkAccessManager;

protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &original, QIODevice *outgoingData = nullptr) override
    {
        const QVariant policy = original.attribute(QNetworkRequest::RedirectPolicyAttribute);
        const auto follows = policy.isValid() ? static_cast<QNetworkRequest::RedirectPolicy>(policy.toInt()) : redirectPolicy();
        if (follows != QNetworkRequest::ManualRedirectPolicy) {
            QNetworkRequest request(original);
            request.setAttribute(QNetworkRequest::Http2AllowedAttribute, false);
            return QNetworkAccessManager::createRequest(op, request, outgoingData);
        }
        return QNetworkAccessManager::createRequest(op, original, outgoingData);
    }
};
