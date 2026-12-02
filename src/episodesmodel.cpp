#include "episodesmodel.h"

#include <QtConcurrent>

#include <QFileInfo>
#include <QSet>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QThread>

namespace {

int fetchEpisodeCount(const QString &dbPath, int feedId)
{
    if (dbPath.isEmpty()) return 0;

    const QString connName = QStringLiteral("casts_episode_count_%1")
        .arg(reinterpret_cast<quintptr>(QThread::currentThreadId()));

    if (QSqlDatabase::contains(connName))
        QSqlDatabase::removeDatabase(connName);

    QSqlDatabase db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connName);
    db.setDatabaseName(dbPath);
    if (!db.open()) {
        QSqlDatabase::removeDatabase(connName);
        return 0;
    }

    QSqlQuery q(db);
    if (feedId > 0) {
        q.prepare(QStringLiteral("SELECT COUNT(*) FROM episodes WHERE feed_id=?"));
        q.addBindValue(feedId);
    } else {
        q.prepare(QStringLiteral("SELECT COUNT(*) FROM episodes"));
    }
    int count = 0;
    if (q.exec() && q.next())
        count = q.value(0).toInt();

    db.close();
    QSqlDatabase::removeDatabase(connName);
    return count;
}

QVector<EpisodeRow> fetchEpisodeRows(const QString &dbPath, int feedId, int limit)
{
    QVector<EpisodeRow> rows;
    if (dbPath.isEmpty()) return rows;

    const QString connName = QStringLiteral("casts_episodes_%1")
        .arg(reinterpret_cast<quintptr>(QThread::currentThreadId()));

    if (QSqlDatabase::contains(connName))
        QSqlDatabase::removeDatabase(connName);

    QSqlDatabase db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connName);
    db.setDatabaseName(dbPath);
    if (!db.open()) {
        QSqlDatabase::removeDatabase(connName);
        return rows;
    }

    QSqlQuery q(db);
    // ponytail: feedId 0 (all feeds) does a full scan + sort, fine for a few
    // thousand rows. If it lags: CREATE INDEX idx_episodes_pub ON episodes(pub_date DESC).
    q.prepare(QStringLiteral(
        "SELECT e.id, e.title, e.duration_sec, e.pub_date,"
        " e.completed, e.local_path, e.position_ms,"
        " (q.episode_id IS NOT NULL), f.title"
        " FROM episodes e"
        " JOIN feeds f ON f.id = e.feed_id"
        " LEFT JOIN queue q ON q.episode_id = e.id")
        + (feedId > 0 ? QStringLiteral(" WHERE e.feed_id=?") : QString())
        + QStringLiteral(
        " ORDER BY e.pub_date DESC"
        " LIMIT ?"));
    if (feedId > 0)
        q.addBindValue(feedId);
    q.addBindValue(limit);

    if (q.exec()) {
        while (q.next()) {
            EpisodeRow r;
            r.id = q.value(0).toInt();
            r.title = q.value(1).toString();
            r.durationSec = q.value(2).toInt();
            r.pubDate = q.value(3).toLongLong();
            r.completed = q.value(4).toInt() != 0;
            const QString local = q.value(5).toString();
            r.downloaded = false;
            if (!local.isEmpty()) {
                QFileInfo info(local);
                // Ignore tiny redirect/error stubs left by older builds.
                r.downloaded = info.isFile() && info.size() >= 64 * 1024;
            }
            r.positionMs = q.value(6).toInt();
            r.inQueue = q.value(7).toInt() != 0;
            r.feedTitle = q.value(8).toString();
            rows.append(r);
        }
    }

    db.close();
    QSqlDatabase::removeDatabase(connName);
    return rows;
}

} // namespace

EpisodesModel::EpisodesModel(QObject *parent)
    : QAbstractListModel(parent)
{
    connect(&m_watcher, &QFutureWatcher<EpisodeLoadResult>::finished,
            this, &EpisodesModel::onLoadFinished);
}

int EpisodesModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_rows.size();
}

QVariant EpisodesModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_rows.size()) return QVariant();
    const EpisodeRow &r = m_rows.at(index.row());
    switch (role) {
    case EpisodeIdRole: return r.id;
    case TitleRole: return r.title;
    case DurationSecRole: return r.durationSec;
    case PubDateRole: return r.pubDate;
    case CompletedRole: return r.completed;
    case DownloadedRole: return r.downloaded;
    case PositionMsRole: return r.positionMs;
    case InQueueRole: return r.inQueue;
    case FeedTitleRole: return r.feedTitle;
    default: return QVariant();
    }
}

QHash<int, QByteArray> EpisodesModel::roleNames() const
{
    return {
        { EpisodeIdRole, "episodeId" },
        { TitleRole, "title" },
        { DurationSecRole, "durationSec" },
        { PubDateRole, "pubDate" },
        { CompletedRole, "completed" },
        { DownloadedRole, "downloaded" },
        { PositionMsRole, "positionMs" },
        { InQueueRole, "inQueue" },
        { FeedTitleRole, "feedTitle" }
    };
}

void EpisodesModel::setDatabasePath(const QString &path)
{
    m_dbPath = path;
}

void EpisodesModel::setLoading(bool loading)
{
    if (m_loading == loading) return;
    m_loading = loading;
    emit loadingChanged();
}

void EpisodesModel::loadFeed(int feedId)
{
    // Same feed again (e.g. EpisodesPage re-activated): refresh in place and keep
    // the loaded page count. Different feed: start empty, don't show the old one.
    if (feedId == m_feedId && m_loadGeneration > 0) {
        startLoad();
        return;
    }
    m_feedId = feedId;
    m_limit = 50;
    startLoad(true);
}

void EpisodesModel::loadAll()
{
    loadFeed(0);
}

void EpisodesModel::loadMore()
{
    if (m_loading || !hasMore()) return;
    m_limit += 50;
    startLoad();
}

void EpisodesModel::reload()
{
    // Never loaded yet: don't turn an unused model into an all-feeds load.
    if (m_loadGeneration > 0)
        startLoad();
}

void EpisodesModel::setInQueue(int episodeId, bool inQueue)
{
    for (int i = 0; i < m_rows.size(); ++i) {
        if (m_rows[i].id == episodeId) {
            if (m_rows[i].inQueue != inQueue) {
                m_rows[i].inQueue = inQueue;
                const QModelIndex idx = index(i);
                emit dataChanged(idx, idx, { InQueueRole });
            }
            return;
        }
    }
}

void EpisodesModel::clearInQueue()
{
    for (int i = 0; i < m_rows.size(); ++i) {
        if (m_rows[i].inQueue) {
            m_rows[i].inQueue = false;
            const QModelIndex idx = index(i);
            emit dataChanged(idx, idx, { InQueueRole });
        }
    }
}

void EpisodesModel::startLoad(bool clear)
{
    if (m_dbPath.isEmpty()) return;

    // Otherwise keep the current rows until the new ones arrive (applyRows diffs
    // them in place, so the list keeps its scroll position, menus and remorse timers).
    if (clear && !m_rows.isEmpty()) {
        beginResetModel();
        m_rows.clear();
        endResetModel();
    }
    setLoading(true);

    const int generation = ++m_loadGeneration;
    const QString dbPath = m_dbPath;
    const int feedId = m_feedId;
    const int limit = m_limit;
    m_watcher.setFuture(QtConcurrent::run([dbPath, feedId, limit, generation]() {
        EpisodeLoadResult result;
        result.generation = generation;
        result.totalCount = fetchEpisodeCount(dbPath, feedId);
        result.rows = fetchEpisodeRows(dbPath, feedId, limit);
        return result;
    }));
}

void EpisodesModel::onLoadFinished()
{
    if (!m_watcher.isFinished()) return;

    const EpisodeLoadResult result = m_watcher.result();
    if (result.generation != m_loadGeneration) return;

    m_totalCount = result.totalCount;
    applyRows(result.rows);
    setLoading(false);
    emit metaChanged();
}

// Turns m_rows into `rows` with row removes/inserts + one dataChanged instead of a
// model reset, so the ListView keeps its position. Both are sorted by pub_date, so
// surviving episodes keep their relative order; if not (a feed changed a date),
// fall back to a reset.
void EpisodesModel::applyRows(const QVector<EpisodeRow> &rows)
{
    QSet<int> newIds;
    for (const EpisodeRow &r : rows)
        newIds.insert(r.id);

    // 1. Remove episodes that are gone (e.g. feed removed).
    for (int i = m_rows.size() - 1; i >= 0; --i) {
        if (!newIds.contains(m_rows.at(i).id)) {
            beginRemoveRows(QModelIndex(), i, i);
            m_rows.remove(i);
            endRemoveRows();
        }
    }

    QSet<int> oldIds;
    for (const EpisodeRow &r : m_rows)
        oldIds.insert(r.id);

    // 2. Survivors must be in the same order in `rows`, otherwise reset.
    int k = 0;
    for (const EpisodeRow &r : rows) {
        if (!oldIds.contains(r.id)) continue;
        if (m_rows.at(k).id != r.id) {
            beginResetModel();
            m_rows = rows;
            endResetModel();
            return;
        }
        ++k;
    }

    // 3. Insert new episodes in runs (refresh: at the top, load more: at the end).
    for (int j = 0; j < rows.size();) {
        if (oldIds.contains(rows.at(j).id)) { ++j; continue; }
        int end = j;
        while (end + 1 < rows.size() && !oldIds.contains(rows.at(end + 1).id))
            ++end;
        beginInsertRows(QModelIndex(), j, end);
        for (int n = j; n <= end; ++n)
            m_rows.insert(n, rows.at(n));
        endInsertRows();
        j = end + 1;
    }

    // 4. Same ids, same order now: copy the values (played, downloaded, progress, queue).
    m_rows = rows;
    if (!m_rows.isEmpty())
        emit dataChanged(index(0), index(m_rows.size() - 1));
}
