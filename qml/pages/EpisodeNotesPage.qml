import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.casts 1.0

Page {
    id: page
    allowedOrientations: Orientation.All

    readonly property int episodeId: PodcastStore.openEpisodeId
    readonly property bool isPlaying: Player.active && Player.episodeId === episodeId
    // Snapshot: nothing changes the episode while this page is open, except
    // the playing one, which uses live Player values below.
    property var info: PodcastStore.episodeInfo(episodeId)
    property string notes: PodcastStore.episodeDescription(episodeId)
    // queueCount in the binding: re-evaluate on every queue change
    readonly property bool queued: PodcastStore.queueCount >= 0 && PodcastStore.isQueued(episodeId)
    // `downloading` in the binding: re-evaluate on every download state change
    // (start, finish, cancel, delete all emit downloadStateChanged).
    readonly property bool downloaded: (PodcastStore.downloading || true)
                                       && PodcastStore.episodeLocalPath(episodeId).length > 0
    readonly property bool rowDownloading: PodcastStore.downloading
                                           && PodcastStore.downloadingEpisodeId === episodeId

    function infoText() {
        var durSec = isPlaying && Player.duration > 0 ? Math.round(Player.duration / 1000)
                                                      : (info.durationSec || 0);
        var posMs = isPlaying ? Player.position : (info.positionMs || 0);
        var dur = PodcastStore.formatDuration(durSec);
        if (info.completed && !isPlaying)
            return qsTr("%1 · Played").arg(dur);
        if (posMs > 0)
            return PodcastStore.formatDuration(Math.floor(posMs / 1000)) + " / " + dur;
        return dur;
    }

    RemorsePopup { id: remorse }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("Copy show notes")
                enabled: page.notes.length > 0
                onClicked: Clipboard.text = page.notes
            }
            MenuItem {
                text: {
                    if (page.rowDownloading)
                        return qsTr("Downloading… %1%").arg(Math.max(0, PodcastStore.downloadPercent))
                    if (page.downloaded)
                        return page.isPlaying ? qsTr("Downloaded") : qsTr("Delete download")
                    return qsTr("Download")
                }
                // The player's episode keeps its file open; don't delete it from under it.
                enabled: page.downloaded ? !page.isPlaying : !PodcastStore.downloading
                onClicked: {
                    if (page.downloaded) {
                        var id = page.episodeId;
                        remorse.execute(qsTr("Deleting download"),
                                        function() { PodcastStore.deleteDownload(id); });
                    } else {
                        PodcastStore.downloadEpisode(page.episodeId);
                    }
                }
            }
            MenuItem {
                visible: page.rowDownloading
                text: qsTr("Cancel download")
                onClicked: PodcastStore.cancelDownload()
            }
            MenuItem {
                text: page.queued ? qsTr("Remove from queue") : qsTr("Add to queue")
                onClicked: page.queued ? PodcastStore.removeFromQueue(page.episodeId)
                                       : PodcastStore.addToQueue(page.episodeId)
            }
            MenuItem {
                text: page.isPlaying ? qsTr("Now playing") : qsTr("Play")
                onClicked: {
                    if (!page.isPlaying)
                        Player.playEpisode(page.episodeId);
                    // replace: Back returns to the list, no player stacked on notes
                    pageStack.replace(Qt.resolvedUrl("PlayerPage.qml"));
                }
            }
        }

        Column {
            id: column
            width: page.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: PodcastStore.openEpisodeTitle.length > 0
                    ? PodcastStore.openEpisodeTitle
                    : qsTr("Show notes")
                description: page.info.feedTitle || ""
                wrapMode: Text.Wrap
                descriptionWrapMode: Text.Wrap
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignRight
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: page.infoText()
            }

            // Detects plain-text URLs and opens them in the browser on tap.
            LinkedLabel {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                color: Theme.primaryColor
                linkColor: Theme.highlightColor
                font.pixelSize: Theme.fontSizeMedium
                plainText: page.notes
            }

            Item { width: 1; height: Theme.paddingLarge }
        }
        VerticalScrollDecorator {}
    }
}
