import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.casts 1.0

SilicaListView {
    id: list

    property var items: PodcastStore.queueItems()
    // Where an episode must go to play next: below the playing episode if it's
    // at the top (it gets removed when it finishes), otherwise the top.
    readonly property int nextIndex: Player.active && items.length > 0
                                     && items[0].episodeId === Player.episodeId ? 1 : 0

    function reload() {
        items = PodcastStore.queueItems();
    }

    Connections {
        target: PodcastStore
        onQueueChanged: reload()
    }

    model: items

    PullDownMenu {
        MenuItem {
            text: qsTr("Clear queue")
            enabled: list.count > 0
            onClicked: PodcastStore.clearQueue() // queueChanged reloads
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

        menu: ContextMenu {
            MenuItem {
                text: queueItem.current ? qsTr("Now playing") : qsTr("Play")
                onClicked: {
                    if (!queueItem.current)
                        Player.playEpisode(modelData.episodeId);
                    pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
                }
            }
            MenuItem {
                // Playing row: "Move to top" (then nextIndex becomes 1 by itself).
                visible: queueItem.current ? index > 0 : index !== list.nextIndex
                text: queueItem.current ? qsTr("Move to top") : qsTr("Play next")
                onClicked: PodcastStore.moveQueueItem(modelData.episodeId,
                                                      queueItem.current ? 0 : list.nextIndex)
            }
            MenuItem {
                text: qsTr("Remove from queue")
                onClicked: {
                    var id = modelData.episodeId;
                    queueItem.remorseAction(qsTr("Removing from queue"),
                                            function() { PodcastStore.removeFromQueue(id); });
                }
            }
        }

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
