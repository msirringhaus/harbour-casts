#include "feedparser.h"

#include <QDateTime>
#include <QRegularExpression>
#include <QXmlStreamReader>

namespace {

QString localName(const QXmlStreamReader &xml)
{
    return xml.name().toString().section(':', -1);
}

QString readText(QXmlStreamReader &xml)
{
    return xml.readElementText().trimmed();
}

QString readLimitedText(QXmlStreamReader &xml, int maxChars)
{
    QString result;
    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isEndElement()) break;
        if (xml.isCharacters()) {
            result += xml.text().toString();
            if (result.size() >= maxChars) {
                while (!(xml.atEnd() || xml.isEndElement()))
                    xml.readNext();
                break;
            }
        }
    }
    return result.trimmed();
}

qint64 epochFromText(const QString &text)
{
    const QDateTime dt = QDateTime::fromString(text.trimmed(), Qt::RFC2822Date);
    return dt.isValid() ? dt.toMSecsSinceEpoch() / 1000 : 0;
}

bool looksLikeAudio(const QString &type, const QString &medium, const QString &url)
{
    return type.startsWith(QStringLiteral("audio"))
        || medium == QLatin1String("audio")
        || url.contains(QStringLiteral(".mp"), Qt::CaseInsensitive)
        || url.contains(QStringLiteral(".ogg"), Qt::CaseInsensitive)
        || url.contains(QStringLiteral(".m4a"), Qt::CaseInsensitive)
        || url.contains(QStringLiteral("audio"), Qt::CaseInsensitive);
}

void setAudioUrl(ParsedEpisode *ep, const QString &url)
{
    if (ep && ep->audioUrl.isEmpty() && !url.isEmpty())
        ep->audioUrl = url;
}

void readAudioElement(QXmlStreamReader &xml, ParsedEpisode *ep)
{
    const QXmlStreamAttributes attrs = xml.attributes();
    const QString type = attrs.value(QStringLiteral("type")).toString();
    const QString medium = attrs.value(QStringLiteral("medium")).toString();
    QString candidate = attrs.value(QStringLiteral("url")).toString();
    if (candidate.isEmpty())
        candidate = attrs.value(QStringLiteral("href")).toString();
    if (looksLikeAudio(type, medium, candidate))
        setAudioUrl(ep, candidate);
    xml.skipCurrentElement();
}

void readChannelImage(QXmlStreamReader &xml, ParsedFeed *out)
{
    const QXmlStreamAttributes attrs = xml.attributes();
    if (attrs.hasAttribute(QStringLiteral("href"))) {
        out->imageUrl = attrs.value(QStringLiteral("href")).toString();
        xml.skipCurrentElement();
        return;
    }
    while (!(xml.atEnd() || (xml.isEndElement() && localName(xml) == QLatin1String("image")))) {
        if (xml.isStartElement() && localName(xml) == QLatin1String("url"))
            out->imageUrl = readText(xml);
        else
            xml.readNext();
    }
}

} // namespace

int FeedParser::parseDuration(const QString &text)
{
    const QString t = text.trimmed();
    if (t.isEmpty()) return 0;
    bool ok = false;
    const int plain = t.toInt(&ok);
    if (ok) return plain;

    const QStringList parts = t.split(':');
    if (parts.size() == 3)
        return parts.at(0).toInt() * 3600 + parts.at(1).toInt() * 60 + parts.at(2).toInt();
    if (parts.size() == 2)
        return parts.at(0).toInt() * 60 + parts.at(1).toInt();
    return 0;
}

namespace {

// "https://www.example.com/x/" -> "example.com/x", to spot links whose text is the URL.
QString bareUrl(QString url)
{
    url.remove(QRegularExpression(QStringLiteral("^https?://(www\\.)?"),
                                  QRegularExpression::CaseInsensitiveOption));
    while (url.endsWith(QLatin1Char('/')))
        url.chop(1);
    return url;
}

// <a href="url">text</a> -> "text (url)", or just "url" if the text is the URL.
// Non-http links (mailto: etc.) keep only their text.
QString keepLinks(const QString &html)
{
    static const QRegularExpression linkRe(
        QStringLiteral("<a\\s[^>]*?href\\s*=\\s*[\"']([^\"']*)[\"'][^>]*>(.*?)</a\\s*>"),
        QRegularExpression::CaseInsensitiveOption | QRegularExpression::DotMatchesEverythingOption);
    static const QRegularExpression tagRe(QStringLiteral("<[^>]*>"));

    QString out;
    int last = 0;
    QRegularExpressionMatchIterator it = linkRe.globalMatch(html);
    while (it.hasNext()) {
        const QRegularExpressionMatch m = it.next();
        out += html.midRef(last, m.capturedStart() - last);
        const QString url = m.captured(1).trimmed();
        QString label = m.captured(2);
        label.remove(tagRe);
        label = label.simplified();
        if (!url.startsWith(QLatin1String("http"), Qt::CaseInsensitive))
            out += label;
        else if (label.isEmpty() || bareUrl(label) == bareUrl(url))
            out += url;
        else
            // Spaces inside the brackets: Silica's LinkParser doesn't detect a URL
            // glued to "(" ... ")". Thin spaces (U+2009) aren't separators for it
            // either (tested); only normal spaces work.
            out += label + QStringLiteral(" ( ") + url + QStringLiteral(" )");
        last = m.capturedEnd();
    }
    out += html.midRef(last);
    return out;
}

// &#8217; / &#x2019; -> the character.
QString decodeNumericEntities(const QString &text)
{
    static const QRegularExpression numRe(QStringLiteral("&#(x[0-9a-fA-F]+|[0-9]+);"));
    QString out;
    int last = 0;
    QRegularExpressionMatchIterator it = numRe.globalMatch(text);
    while (it.hasNext()) {
        const QRegularExpressionMatch m = it.next();
        out += text.midRef(last, m.capturedStart() - last);
        const QString code = m.captured(1);
        bool ok = false;
        const uint cp = code.startsWith(QLatin1Char('x')) ? code.mid(1).toUInt(&ok, 16)
                                                          : code.toUInt(&ok, 10);
        if (ok && cp > 0 && cp <= 0x10FFFF)
            out += QString::fromUcs4(&cp, 1);
        else
            out += m.captured(0);
        last = m.capturedEnd();
    }
    out += text.midRef(last);
    return out;
}

} // namespace

// HTML show notes -> plain text for LinkedLabel: keeps link URLs (tappable there)
// and paragraph / line / list structure as newlines.
QString FeedParser::cleanDescription(const QString &html)
{
    QString text = html;
    static const QRegularExpression anyTag(QStringLiteral("<[a-zA-Z/!][^>]*>"));
    if (text.contains(anyTag)) {
        // HTML: source line breaks mean nothing, only tags do.
        text.replace(QRegularExpression(QStringLiteral("\\s+")), QStringLiteral(" "));
        text = keepLinks(text);
        const QRegularExpression::PatternOption ci = QRegularExpression::CaseInsensitiveOption;
        text.replace(QRegularExpression(QStringLiteral("<br\\s*/?>"), ci), QStringLiteral("\n"));
        text.replace(QRegularExpression(QStringLiteral("</(p|div|h[1-6]|tr|ul|ol|blockquote)\\s*>"), ci),
                     QStringLiteral("\n\n"));
        text.replace(QRegularExpression(QStringLiteral("<li[^>]*>"), ci), QStringLiteral("\n• "));
        text.remove(QRegularExpression(QStringLiteral("<[^>]*>")));
    }

    text = decodeNumericEntities(text);
    text.replace(QStringLiteral("&nbsp;"), QStringLiteral(" "));
    text.replace(QStringLiteral("&lt;"), QStringLiteral("<"));
    text.replace(QStringLiteral("&gt;"), QStringLiteral(">"));
    text.replace(QStringLiteral("&quot;"), QStringLiteral("\""));
    text.replace(QStringLiteral("&apos;"), QStringLiteral("'"));
    text.replace(QStringLiteral("&amp;"), QStringLiteral("&")); // last: "&amp;lt;" stays "&lt;"

    // Collapse spaces within lines, trim lines, at most one empty line in a row.
    text.replace(QRegularExpression(QStringLiteral("[ \\t\\r\\x{00A0}]+")), QStringLiteral(" "));
    QStringList lines = text.split(QLatin1Char('\n'));
    for (QString &line : lines)
        line = line.trimmed();
    text = lines.join(QLatin1Char('\n'));
    text.replace(QRegularExpression(QStringLiteral("\\n{3,}")), QStringLiteral("\n\n"));

    text = text.trimmed();
    if (text.length() > 4000)
        text = text.left(4000).trimmed() + QStringLiteral("…");
    return text;
}

bool FeedParser::parseRss(const QByteArray &data, const QString &feedUrl, ParsedFeed *out)
{
    if (!out || data.isEmpty()) return false;
    *out = ParsedFeed();
    out->url = feedUrl;

    QXmlStreamReader xml(data);
    bool inChannel = false;
    ParsedEpisode currentItem;
    bool inItem = false;

    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isStartElement()) {
            const QString tag = localName(xml);
            if (tag == QLatin1String("channel") || tag == QLatin1String("feed")) {
                inChannel = true;
            } else if (inChannel && tag == QLatin1String("title") && out->title.isEmpty() && !inItem) {
                out->title = readText(xml).simplified(); // no line breaks in titles
            } else if (inChannel && tag == QLatin1String("description") && out->description.isEmpty() && !inItem) {
                out->description = FeedParser::cleanDescription(readLimitedText(xml, 2000));
            } else if (inChannel && tag == QLatin1String("image") && out->imageUrl.isEmpty() && !inItem) {
                readChannelImage(xml, out);
            } else if (inChannel && (tag == QLatin1String("item") || tag == QLatin1String("entry"))) {
                inItem = true;
                currentItem = ParsedEpisode();
            } else if (inItem) {
                if (tag == QLatin1String("title"))
                    currentItem.title = readText(xml).simplified();
                else if (tag == QLatin1String("guid") || tag == QLatin1String("id"))
                    currentItem.guid = readText(xml);
                else if (tag == QLatin1String("description") || tag == QLatin1String("summary")
                         || tag == QLatin1String("encoded")) {
                    // content:encoded is usually the full HTML show notes (with links):
                    // it replaces an earlier description/summary instead of being skipped.
                    if (tag == QLatin1String("encoded") || currentItem.description.isEmpty()) {
                        const QString d = FeedParser::cleanDescription(readLimitedText(xml, 16000));
                        if (!d.isEmpty())
                            currentItem.description = d;
                    } else {
                        xml.skipCurrentElement();
                    }
                }
                else if (tag == QLatin1String("content")) {
                    const QString url = xml.attributes().value(QStringLiteral("url")).toString();
                    if (!url.isEmpty())
                        readAudioElement(xml, &currentItem);
                    else
                        xml.skipCurrentElement();
                } else if (tag == QLatin1String("pubDate") || tag == QLatin1String("published") || tag == QLatin1String("updated"))
                    currentItem.pubDate = epochFromText(readText(xml));
                else if (tag == QLatin1String("duration"))
                    currentItem.durationSec = parseDuration(readText(xml));
                else if (tag == QLatin1String("enclosure") || tag == QLatin1String("link"))
                    readAudioElement(xml, &currentItem);
                else
                    xml.skipCurrentElement();
            } else if (inChannel) {
                // Unknown channel metadata (itunes:*, atom:link, etc.)
                xml.skipCurrentElement();
            }
            // Root wrappers (<rss>, <RDF>) are left open so <channel>/<feed> is reached.
        } else if (xml.isEndElement()) {
            const QString tag = localName(xml);
            if (tag == QLatin1String("item") || tag == QLatin1String("entry")) {
                if (!currentItem.audioUrl.isEmpty()) {
                    if (currentItem.guid.isEmpty())
                        currentItem.guid = currentItem.audioUrl;
                    if (currentItem.title.isEmpty())
                        currentItem.title = currentItem.guid;
                    out->episodes.append(currentItem);
                }
                inItem = false;
            }
        }
    }

    return !out->title.isEmpty() && !out->episodes.isEmpty();
}

QVector<OpmlOutline> FeedParser::parseOpml(const QByteArray &data)
{
    QVector<OpmlOutline> outlines;
    QXmlStreamReader xml(data);
    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isStartElement() && localName(xml) == QLatin1String("outline")) {
            const QXmlStreamAttributes attrs = xml.attributes();
            const QString xmlUrl = attrs.value(QStringLiteral("xmlUrl")).toString();
            if (!xmlUrl.isEmpty()) {
                OpmlOutline o;
                o.xmlUrl = xmlUrl;
                o.title = attrs.value(QStringLiteral("title")).toString();
                if (o.title.isEmpty())
                    o.title = attrs.value(QStringLiteral("text")).toString();
                outlines.append(o);
            }
        }
    }
    return outlines;
}
