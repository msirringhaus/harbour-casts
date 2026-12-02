import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.casts 1.0

SilicaListView {
    id: list

    property var items: PodcastStore.queueItems()

    function reload() {
        items = PodcastStore.queueItems();
    }

    Connections {
        target: PodcastStore
        onQueueChanged: reload()
    }

    Component.onCompleted: reload()

    model: items

    PullDownMenu {
        MenuItem {
            text: qsTr("Clear queue")
            enabled: list.count > 0
            onClicked: {
                PodcastStore.clearQueue();
                reload();
            }
        }
        MenuItem {
            visible: Player.active
            text: qsTr("Now playing")
            onClicked: pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"))
        }
    }

    ViewPlaceholder {
        enabled: list.count === 0
        text: qsTr("Queue is empty")
        hintText: qsTr("Add episodes from podcast feeds")
    }

    delegate: ListItem {
        id: queueItem
        property bool current: Player.active && modelData.episodeId === Player.episodeId

        width: list.width
        contentHeight: Theme.itemSizeMedium
        // Tap never interrupts playback: open notes (or the player if this one plays).
        onClicked: {
            if (current) {
                pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
            } else {
                PodcastStore.openEpisodeNotes(modelData.episodeId);
                pageStack.push(Qt.resolvedUrl("../pages/EpisodeNotesPage.qml"));
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * Theme.horizontalPageMargin
                   - metaLbl.width - Theme.paddingMedium
                   - (playingIcon.visible ? playingIcon.width + Theme.paddingSmall : 0)

            Label {
                width: parent.width
                text: modelData.title
                color: queueItem.current ? Theme.highlightColor : Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium
                maximumLineCount: 1
                truncationMode: TruncationMode.Fade
            }

            Label {
                width: parent.width
                text: modelData.feedTitle
                color: queueItem.current ? Theme.secondaryHighlightColor : Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
                maximumLineCount: 1
                truncationMode: TruncationMode.Fade
            }
        }

        Label {
            id: metaLbl
            anchors {
                right: playingIcon.visible ? playingIcon.left : parent.right
                rightMargin: playingIcon.visible ? Theme.paddingSmall : Theme.horizontalPageMargin
                verticalCenter: parent.verticalCenter
            }
            // Only the playing row follows Player.position (live).
            text: modelData.completed
                  ? PodcastStore.formatDuration(modelData.durationSec)
                  : PodcastStore.formatProgress(
                        queueItem.current ? Player.position : modelData.positionMs,
                        queueItem.current && Player.duration > 0
                            ? Math.round(Player.duration / 1000) : modelData.durationSec)
            color: queueItem.current ? Theme.secondaryHighlightColor : Theme.secondaryColor
            font.pixelSize: Theme.fontSizeSmall
        }

        Icon {
            id: playingIcon
            visible: queueItem.current
            anchors {
                right: parent.right
                rightMargin: Theme.horizontalPageMargin
                verticalCenter: parent.verticalCenter
            }
            source: Player.playing ? "image://theme/icon-m-play" : "image://theme/icon-m-pause"
            highlighted: true
        }
    }

    VerticalScrollDecorator {}
}
