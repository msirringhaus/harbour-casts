import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.hotpods 1.0

// Delegate for EpisodesModel rows (EpisodesPage and the Episodes tab).
ListItem {
    id: episodeItem

    // Show "feed title · date" under the title (cross-feed list).
    property bool showFeed: false

    property bool rowDownloading: PodcastStore.downloading
                                  && PodcastStore.downloadingEpisodeId === episodeId
    property bool loadedInPlayer: Player.active && Player.episodeId === episodeId

    width: ListView.view.width
    contentHeight: showFeed ? Theme.itemSizeLarge : Theme.itemSizeMedium

    menu: ContextMenu {
        MenuItem {
            text: qsTr("Play")
            onClicked: {
                Player.playEpisode(episodeId);
                pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
            }
        }
        MenuItem {
            text: {
                if (episodeItem.rowDownloading)
                    return qsTr("Downloading… %1%").arg(Math.max(0, PodcastStore.downloadPercent))
                if (downloaded)
                    return episodeItem.loadedInPlayer ? qsTr("Downloaded") : qsTr("Delete download")
                return qsTr("Download")
            }
            // The player's episode keeps its file open; don't delete it from under it.
            enabled: downloaded ? !episodeItem.loadedInPlayer : !PodcastStore.downloading
            onClicked: {
                if (downloaded) {
                    var id = episodeId;
                    episodeItem.remorseAction(qsTr("Deleting download"),
                                             function() { PodcastStore.deleteDownload(id); });
                } else {
                    PodcastStore.downloadEpisode(episodeId);
                }
            }
        }
        MenuItem {
            visible: episodeItem.rowDownloading
            text: qsTr("Cancel download")
            onClicked: PodcastStore.cancelDownload()
        }
        MenuItem {
            text: inQueue ? qsTr("Remove from queue") : qsTr("Add to queue")
            onClicked: {
                if (inQueue)
                    PodcastStore.removeFromQueue(episodeId);
                else
                    PodcastStore.addToQueue(episodeId);
            }
        }
        MenuItem {
            text: completed ? qsTr("Mark unplayed") : qsTr("Mark played")
            onClicked: PodcastStore.markCompleted(episodeId, !completed)
        }
    }

    // Tap never interrupts playback: open notes (or the player if this one plays).
    onClicked: {
        if (Player.active && Player.episodeId === episodeId) {
            pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
        } else {
            PodcastStore.openEpisodeNotes(episodeId);
            pageStack.push(Qt.resolvedUrl("../pages/EpisodeNotesPage.qml"));
        }
    }

    Label {
        id: titleLbl
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: episodeItem.showFeed ? -feedLbl.height / 2 : 0
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * Theme.horizontalPageMargin - metaCol.width - Theme.paddingMedium
        text: title
        color: completed ? Theme.secondaryColor : Theme.primaryColor
        font.pixelSize: Theme.fontSizeMedium
        maximumLineCount: 1
        truncationMode: TruncationMode.Fade
    }

    Label {
        id: feedLbl
        visible: episodeItem.showFeed
        anchors.top: titleLbl.bottom
        x: Theme.horizontalPageMargin
        width: titleLbl.width
        text: feedTitle + " · " + PodcastStore.formatRelativeDate(pubDate)
        color: Theme.secondaryColor
        font.pixelSize: Theme.fontSizeExtraSmall
        maximumLineCount: 1
        truncationMode: TruncationMode.Fade
    }

    // Right column: status icons right-aligned above the time, so they sit in
    // the same place whatever the time's length and never cover the title.
    Column {
        id: metaCol
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
        }

        Row {
            anchors.right: parent.right
            spacing: Theme.paddingSmall

            Icon {
                visible: inQueue
                // No icon-s-* playlist icon in the theme: scale the medium one.
                source: "image://theme/icon-m-media-playlists"
                width: Theme.iconSizeSmall
                height: Theme.iconSizeSmall
                sourceSize { width: Theme.iconSizeSmall; height: Theme.iconSizeSmall }
                opacity: 0.7
            }
            Icon {
                visible: downloaded && !episodeItem.rowDownloading
                source: "image://theme/icon-s-device-download"
                opacity: 0.7
            }
            Icon {
                visible: episodeItem.rowDownloading
                source: "image://theme/icon-s-cloud-download"
                opacity: 0.9
            }
        }

        Label {
            id: metaLbl
            anchors.right: parent.right
            text: episodeItem.rowDownloading
                  ? (PodcastStore.downloadPercent >= 0
                     ? qsTr("%1%").arg(PodcastStore.downloadPercent)
                     : qsTr("…"))
                  : (completed ? PodcastStore.formatDuration(durationSec)
                               // Only the loaded episode's row follows Player.position (live).
                               : PodcastStore.formatProgress(
                                     episodeItem.loadedInPlayer ? Player.position : positionMs,
                                     episodeItem.loadedInPlayer && Player.duration > 0
                                         ? Math.round(Player.duration / 1000) : durationSec))
            color: episodeItem.rowDownloading ? Theme.highlightColor : Theme.secondaryColor
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    ProgressBar {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        visible: episodeItem.rowDownloading && PodcastStore.downloadPercent >= 0
        minimumValue: 0
        maximumValue: 100
        value: Math.max(0, PodcastStore.downloadPercent)
        leftMargin: Theme.horizontalPageMargin
        rightMargin: Theme.horizontalPageMargin
        height: Theme.paddingSmall
    }
}
