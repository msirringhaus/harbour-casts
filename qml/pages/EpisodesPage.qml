import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.casts 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    onStatusChanged: {
        if (status === PageStatus.Active)
            PodcastStore.loadEpisodes(PodcastStore.openFeedId)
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
            // Most destructive at the top, farthest from the finger.
            MenuItem {
                text: qsTr("Remove subscription")
                onClicked: remorse.execute(qsTr("Removing subscription"), function() {
                    PodcastStore.removeFeed(PodcastStore.openFeedId);
                    pageStack.pop();
                })
            }
            MenuItem {
                text: qsTr("Delete played downloads")
                onClicked: {
                    var feed = PodcastStore.openFeedId, keep = Player.episodeId;
                    remorse.execute(qsTr("Deleting played downloads"), function() {
                        PodcastStore.deletePlayedDownloads(feed, keep);
                    });
                }
            }
            MenuItem {
                visible: PodcastStore.downloading
                text: qsTr("Cancel download")
                onClicked: PodcastStore.cancelDownload()
            }
            MenuItem {
                text: qsTr("Refresh feed")
                enabled: !PodcastStore.busy
                onClicked: PodcastStore.refreshFeed(PodcastStore.openFeedId)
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

        // Same as the Episodes tab (AllEpisodesView).
        PushUpMenu {
            visible: list.model.hasMore
            busy: list.model.loading
            MenuItem {
                text: qsTr("Load older episodes")
                enabled: !list.model.loading
                onClicked: list.model.loadMore()
            }
        }

        VerticalScrollDecorator {}
    }
}
