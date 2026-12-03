#include "artworkcache.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QStandardPaths>
#include <QUrl>
#include <QDebug>

namespace {

// File type from the content, not the name: some servers send e.g. a JPEG
// under a .png URL, and Qt picks the decoder for local files by extension.
// Invalid (not an image) for HTML error/redirect bodies.
QMimeType imageType(const QMimeType &type)
{
    return type.name().startsWith(QLatin1String("image/")) ? type : QMimeType();
}

QString upgradeToHttps(const QString &remoteUrl)
{
    QUrl url(remoteUrl);
    if (url.scheme() == QLatin1String("http")) {
        url.setScheme(QStringLiteral("https"));
        return url.toString();
    }
    return remoteUrl;
}

} // namespace

ArtworkCache::ArtworkCache(QNetworkAccessManager *nam, QObject *parent)
    : QObject(parent)
    , m_nam(nam)
{
}

QString ArtworkCache::cacheDir() const
{
    const QString base = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    const QString dir = base + QStringLiteral("/artwork");
    QDir().mkpath(dir);
    return dir;
}

QString ArtworkCache::localPath(int feedId) const
{
    if (feedId <= 0) return QString();
    const QDir dir(cacheDir());
    const QStringList matches = dir.entryList(
        QStringList() << QString::number(feedId) + QStringLiteral(".*"),
        QDir::Files);
    if (matches.isEmpty()) return QString();
    const QString path = dir.filePath(matches.first());
    // Reject leftover redirect/error bodies (e.g. 167-byte CloudFront HTML).
    const QFileInfo info(path);
    if (info.size() < 256)
        return QString();
    const QMimeType type = imageType(
        QMimeDatabase().mimeTypeForFile(path, QMimeDatabase::MatchContent));
    if (!type.isValid())
        return QString();
    // Cached under the wrong extension (before the type came from the data):
    // rename once so QML picks the right decoder.
    if (!type.suffixes().contains(info.suffix().toLower())) {
        const QString fixed = dir.filePath(QString::number(feedId) + QLatin1Char('.')
                                           + type.preferredSuffix());
        QFile::remove(fixed); // rename() won't overwrite
        if (QFile::rename(path, fixed))
            return fixed;
    }
    return path;
}

QString ArtworkCache::resolve(int feedId, const QString &remoteUrl) const
{
    const QString local = localPath(feedId);
    if (!local.isEmpty())
        return QUrl::fromLocalFile(local).toString();
    return remoteUrl;
}

void ArtworkCache::prefetch(int feedId, const QString &remoteUrl)
{
    if (!m_nam || feedId <= 0 || remoteUrl.isEmpty()) return;
    if (!localPath(feedId).isEmpty()) {
        emit artworkCached(feedId);
        return;
    }
    if (m_inFlight.contains(feedId)) return;

    // Drop any corrupt cache entry so we can rewrite it.
    const QDir dir(cacheDir());
    const QStringList matches = dir.entryList(
        QStringList() << QString::number(feedId) + QStringLiteral(".*"),
        QDir::Files);
    for (const QString &name : matches)
        QFile::remove(dir.filePath(name));

    QNetworkRequest req;
    req.setUrl(QUrl(upgradeToHttps(remoteUrl)));
    req.setRawHeader("User-Agent",
                     "Mozilla/5.0 (Mobile; Sailfish; rv:1.0) harbour-casts/2.0");
    req.setRawHeader("Accept", "image/*,*/*;q=0.2");
#if QT_VERSION >= QT_VERSION_CHECK(5, 6, 0)
    req.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
#endif
    QNetworkReply *reply = m_nam->get(req);
    m_inFlight.insert(feedId);
    m_replyFeedIds.insert(reply, feedId);
    connect(reply, &QNetworkReply::finished, this, &ArtworkCache::onReplyFinished);
}

void ArtworkCache::onReplyFinished()
{
    QNetworkReply *reply = qobject_cast<QNetworkReply *>(sender());
    if (!reply) return;

    const int feedId = m_replyFeedIds.take(reply);
    m_inFlight.remove(feedId);

    if (reply->error() == QNetworkReply::NoError) {
        const QByteArray data = reply->readAll();
        QMimeDatabase db;
        const QMimeType type = imageType(db.mimeTypeForData(data));
        if (type.isValid()) {
            // Only URLs with an image extension (others give octet-stream).
            const QMimeType claimed = imageType(db.mimeTypeForFile(
                reply->url().path(), QMimeDatabase::MatchExtension));
            if (claimed.isValid() && claimed != type)
                qWarning() << "Artwork for feed" << feedId << "URL says" << claimed.name()
                           << "but data is" << type.name() << reply->url();
            const QString path = cacheDir() + QLatin1Char('/')
                + QString::number(feedId) + QLatin1Char('.') + type.preferredSuffix();
            QFile f(path);
            if (f.open(QIODevice::WriteOnly)) {
                f.write(data);
                f.close();
                emit artworkCached(feedId);
            }
        } else {
            qWarning() << "Artwork fetch not an image for feed" << feedId
                       << "bytes" << data.size()
                       << "url" << reply->url();
        }
    } else {
        qWarning() << "Artwork fetch failed for feed" << feedId
                   << reply->errorString() << reply->url();
    }

    reply->deleteLater();
}
