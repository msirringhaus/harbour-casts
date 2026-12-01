import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.casts 1.0

SilicaListView {
    id: list

    PullDownMenu {
        busy: PodcastStore.busy
        MenuItem {
            text: qsTr("Refresh all")
            enabled: !PodcastStore.busy
            onClicked: PodcastStore.refreshAll()
        }
        MenuItem {
            visible: Player.active
            text: qsTr("Now playing")
            onClicked: pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"))
        }
        MenuLabel {
            visible: text.length > 0
            text: PodcastStore.statusMessage
        }
    }

    ViewPlaceholder {
        enabled: true
        text: qsTr("Episodes")
        hintText: qsTr("Chronological feed will be implemented in Phase 2")
    }

    VerticalScrollDecorator {}
}
