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
        width: list.width
        contentHeight: Theme.itemSizeMedium
        onClicked: {
            Player.playEpisode(modelData.episodeId);
            pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"));
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * Theme.horizontalPageMargin

            Label {
                width: parent.width
                text: modelData.title
                color: Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium
                maximumLineCount: 1
                truncationMode: TruncationMode.Fade
            }

            Label {
                width: parent.width
                text: modelData.feedTitle
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
                maximumLineCount: 1
                truncationMode: TruncationMode.Fade
            }
        }
    }

    VerticalScrollDecorator {}
}
