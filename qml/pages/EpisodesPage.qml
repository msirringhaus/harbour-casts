import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.Notifications 1.0
import harbour.casts 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    onStatusChanged: {
        if (status === PageStatus.Active)
            PodcastStore.loadEpisodes(PodcastStore.openFeedId)
    }

    Connections {
        target: PodcastStore
        onError: function(message) {
            notification.summary = qsTr("Casts")
            notification.body = message
            notification.previewSummary = qsTr("Download failed")
            notification.previewBody = message
            notification.icon = "image://theme/icon-lock-warning"
            notification.publish()
        }
        onDownloadFinished: function(episodeId, success) {
            if (!success)
                return
            notification.summary = qsTr("Casts")
            notification.body = qsTr("Episode downloaded")
            notification.previewSummary = qsTr("Downloaded")
            notification.previewBody = PodcastStore.statusMessage
            notification.icon = "image://theme/icon-lock-installed"
            notification.publish()
        }
    }

    Notification {
        id: notification
        appName: qsTr("Casts")
        appIcon: "image://theme/icon-m-cloud-download"
        previewBody: ""
    }

    BusyIndicator {
        anchors.centerIn: parent
        running: PodcastStore.episodesLoading && list.count === 0
        size: BusyIndicatorSize.Large
        z: 1
    }

    RemorsePopup { id: remorse }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: PodcastStore.episodesModel

        PullDownMenu {
            busy: PodcastStore.busy || PodcastStore.episodesLoading || PodcastStore.downloading
            MenuItem {
                text: qsTr("Refresh feed")
                enabled: !PodcastStore.busy
                onClicked: PodcastStore.refreshFeed(PodcastStore.openFeedId)
            }
            MenuItem {
                visible: PodcastStore.downloading
                text: qsTr("Cancel download")
                onClicked: PodcastStore.cancelDownload()
            }
            MenuItem {
                text: qsTr("Remove subscription")
                onClicked: remorse.execute(qsTr("Removing subscription"), function() {
                    PodcastStore.removeFeed(PodcastStore.openFeedId);
                    pageStack.pop();
                })
            }
        }

        header: PageHeader {
            title: PodcastStore.openFeedTitle.length > 0
                ? PodcastStore.openFeedTitle
                : qsTr("Episodes")
            description: {
                if (PodcastStore.downloading) {
                    if (PodcastStore.downloadPercent >= 0)
                        return qsTr("Downloading… %1%").arg(PodcastStore.downloadPercent)
                    return qsTr("Downloading…")
                }
                if (PodcastStore.episodesLoading)
                    return qsTr("Loading…")
                return qsTr("%1 of %2 episodes").arg(list.count).arg(PodcastStore.episodesTotalCount)
            }
        }

        delegate: EpisodeListItem {}

        footer: BackgroundItem {
            width: list.width
            height: Theme.itemSizeMedium
            visible: PodcastStore.episodesHasMore && !PodcastStore.episodesLoading
            onClicked: PodcastStore.loadMoreEpisodes()

            Label {
                anchors.centerIn: parent
                text: qsTr("Load more")
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeMedium
            }
        }

        VerticalScrollDecorator {}
    }
}
