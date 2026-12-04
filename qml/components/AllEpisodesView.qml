import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.hotpods 1.0

// No own list header: MainPage sets the tab-bar spacer as `header`.
SilicaListView {
    id: list

    model: PodcastStore.allEpisodesModel
    Component.onCompleted: model.loadAll()

    PullDownMenu {
        busy: PodcastStore.busy || list.model.loading || PodcastStore.downloading
        MenuItem {
            text: qsTr("Delete played downloads")
            onClicked: {
                var keep = Player.episodeId;
                // No RemorsePopup in this view: Silica creates one on the page.
                Remorse.popupAction(pageStack.currentPage, qsTr("Deleting played downloads"),
                                    function() { PodcastStore.deletePlayedDownloads(0, keep); });
            }
        }
        MenuItem {
            text: qsTr("Refresh all")
            enabled: !PodcastStore.busy
            onClicked: PodcastStore.refreshAll()
        }
        MenuItem {
            visible: PodcastStore.downloading
            text: qsTr("Cancel download")
            onClicked: PodcastStore.cancelDownload()
        }
        MenuItem {
            visible: Player.active
            text: qsTr("Now playing")
            onClicked: pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"))
        }
    }

    PushUpMenu {
        visible: list.model.hasMore
        busy: list.model.loading
        MenuItem {
            text: qsTr("Load older episodes")
            enabled: !list.model.loading
            // After the menu has closed: loading while it bounces back makes the
            // list follow the growing bottom down to the last new episode.
            onDelayedClick: list.model.loadMore()
        }
    }

    delegate: EpisodeListItem { showFeed: true }

    BusyIndicator {
        parent: list // not contentItem, so it doesn't scroll
        anchors.centerIn: parent
        running: list.model.loading && list.count === 0
        size: BusyIndicatorSize.Large
    }

    ViewPlaceholder {
        enabled: list.count === 0 && !list.model.loading
        text: qsTr("No episodes")
        hintText: qsTr("Pull down to refresh your subscriptions")
    }

    VerticalScrollDecorator {}
}
