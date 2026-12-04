import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.hotpods 1.0

SilicaListView {
    id: list

    property int topEpisodeId: 0
    // Move mode: episode being moved (0 = off). Tap a row to put it there.
    property int movingId: 0
    // Where an episode must go to play next: below the playing episode if it's
    // at the top (it gets removed when it finishes), otherwise the top.
    readonly property int nextIndex: Player.active && topEpisodeId === Player.episodeId ? 1 : 0

    // Sync row by row instead of replacing the model, so the list keeps its
    // scroll position, open menus and running remorse timers.
    // ponytail: O(n²) search, fine for queues of a few dozen episodes.
    function reload() {
        var items = PodcastStore.queueItems();
        var ids = items.map(function(it) { return it.episodeId; });
        // 1. Remove episodes that left the queue.
        for (var i = queueModel.count - 1; i >= 0; --i)
            if (ids.indexOf(queueModel.get(i).episodeId) < 0)
                queueModel.remove(i);
        // 2. Put each episode at its position: insert new, move existing, update values.
        for (var j = 0; j < items.length; ++j) {
            var at = -1;
            for (var k = j; k < queueModel.count; ++k) {
                if (queueModel.get(k).episodeId === items[j].episodeId) {
                    at = k;
                    break;
                }
            }
            if (at < 0) {
                queueModel.insert(j, items[j]);
            } else {
                if (at !== j)
                    queueModel.move(at, j, 1);
                queueModel.set(j, items[j]);
            }
        }
        topEpisodeId = items.length > 0 ? items[0].episodeId : 0;
        if (movingId > 0 && ids.indexOf(movingId) < 0)
            movingId = 0; // moving episode left the queue (finished, removed)
    }

    Connections {
        target: PodcastStore
        onQueueChanged: reload()
        onDownloadStateChanged: reload() // download icon (start/finish/cancel/delete)
    }

    Component.onCompleted: reload()

    ListModel { id: queueModel }
    model: queueModel

    PullDownMenu {
        MenuItem {
            visible: list.movingId > 0
            text: qsTr("Cancel move")
            onClicked: list.movingId = 0
        }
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
        property bool current: Player.active && model.episodeId === Player.episodeId
        property bool moving: list.movingId === model.episodeId
        property bool rowDownloading: PodcastStore.downloading
                                      && PodcastStore.downloadingEpisodeId === model.episodeId

        width: list.width
        contentHeight: Theme.itemSizeMedium
        highlighted: down || menuOpen || moving
        // No long-press menu while moving. Inline menu, not a Component: a
        // Component menu is destroyed on close, which kills the context of the
        // remorse callback below ("Cannot call method 'removeFromQueue' of undefined").
        showMenuOnPressAndHold: list.movingId === 0
        menu: ContextMenu {
            MenuItem {
                text: queueItem.current ? qsTr("Now playing") : qsTr("Play")
                onClicked: {
                    if (!queueItem.current)
                        Player.playEpisode(model.episodeId);
                    pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
                }
            }
            MenuItem {
                // Playing row: "Move to top" (then nextIndex becomes 1 by itself).
                visible: queueItem.current ? index > 0 : index !== list.nextIndex
                text: queueItem.current ? qsTr("Move to top") : qsTr("Play next")
                onClicked: PodcastStore.moveQueueItem(model.episodeId,
                                                      queueItem.current ? 0 : list.nextIndex)
            }
            MenuItem {
                visible: list.count > 1
                text: qsTr("Move")
                onClicked: list.movingId = model.episodeId
            }
            MenuItem {
                text: qsTr("Remove from queue")
                onClicked: {
                    var id = model.episodeId;
                    queueItem.remorseAction(qsTr("Removing from queue"),
                                            function() { PodcastStore.removeFromQueue(id); });
                }
            }
        }

        // Tap never interrupts playback: open notes (or the player if this one plays).
        onClicked: {
            if (list.movingId > 0) {
                // Tap the moving row = cancel; any other row = put it there
                // (lands after it when moving down, before it when moving up).
                if (!moving)
                    PodcastStore.moveQueueItem(list.movingId, index);
                list.movingId = 0;
            } else if (current) {
                pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
            } else {
                PodcastStore.openEpisodeNotes(model.episodeId);
                pageStack.push(Qt.resolvedUrl("../pages/EpisodeNotesPage.qml"));
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * Theme.horizontalPageMargin
                   - metaCol.width - Theme.paddingMedium
                   - (playingIcon.visible ? playingIcon.width + Theme.paddingSmall : 0)

            Label {
                width: parent.width
                text: model.title
                color: queueItem.current || queueItem.moving ? Theme.highlightColor : Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium
                maximumLineCount: 1
                truncationMode: TruncationMode.Fade
            }

            Label {
                width: parent.width
                text: queueItem.moving ? qsTr("Tap where to put it") : model.feedTitle
                color: queueItem.current || queueItem.moving ? Theme.secondaryHighlightColor : Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
                maximumLineCount: 1
                truncationMode: TruncationMode.Fade
            }
        }

        // Right column (as in EpisodeListItem): download icon above the time.
        Column {
            id: metaCol
            anchors {
                right: playingIcon.visible ? playingIcon.left : parent.right
                rightMargin: playingIcon.visible ? Theme.paddingSmall : Theme.horizontalPageMargin
                verticalCenter: parent.verticalCenter
            }

            Row {
                anchors.right: parent.right
                Icon {
                    visible: model.downloaded && !queueItem.rowDownloading
                    source: "image://theme/icon-s-device-download"
                    opacity: 0.7
                }
                Icon {
                    visible: queueItem.rowDownloading
                    source: "image://theme/icon-s-cloud-download"
                    opacity: 0.9
                }
            }

            Label {
                id: metaLbl
                anchors.right: parent.right
                // Only the playing row follows Player.position (live).
                text: model.completed
                      ? PodcastStore.formatDuration(model.durationSec)
                      : PodcastStore.formatProgress(
                            queueItem.current ? Player.position : model.positionMs,
                            queueItem.current && Player.duration > 0
                                ? Math.round(Player.duration / 1000) : model.durationSec)
                color: queueItem.current ? Theme.secondaryHighlightColor : Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
            }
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
