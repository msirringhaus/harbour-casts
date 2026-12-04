import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.hotpods 1.0

SilicaListView {
    id: list
    model: PodcastStore.subscriptionsModel

    PullDownMenu {
        busy: PodcastStore.busy
        MenuItem { // rarely used: top, farthest from the finger
            text: qsTr("Settings")
            onClicked: pageStack.push(Qt.resolvedUrl("../pages/SettingsPage.qml"))
        }
        MenuItem {
            text: qsTr("Add podcast")
            onClicked: pageStack.push(Qt.resolvedUrl("../pages/AddPodcastPage.qml"))
        }
        MenuItem {
            text: qsTr("Refresh all")
            enabled: !PodcastStore.busy
            // After the menu has closed: feeds arriving (list resets) while it
            // bounces back make it snap open/closed.
            onDelayedClick: PodcastStore.refreshAll()
        }
        MenuItem {
            visible: Player.active
            text: qsTr("Now playing")
            onClicked: pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"))
        }
    }

    ViewPlaceholder {
        enabled: list.count === 0 && !PodcastStore.busy
        text: qsTr("No subscriptions")
        hintText: qsTr("Pull down to add a podcast")
    }

    delegate: BackgroundItem {
        width: list.width
        height: Theme.itemSizeLarge
        onClicked: {
            PodcastStore.openFeed(feedId);
            pageStack.push(Qt.resolvedUrl("../pages/EpisodesPage.qml"));
        }
        Item {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * Theme.horizontalPageMargin
            height: parent.height

            Image {
                id: art
                width: Theme.itemSizeMedium
                height: Theme.itemSizeMedium
                anchors.verticalCenter: parent.verticalCenter
                source: imageUrl.length > 0 ? imageUrl : "image://theme/icon-m-audio"
                fillMode: Image.PreserveAspectCrop
                smooth: true
                opacity: refreshSpinner.running ? 0.4 : 1.0
            }

            // Sibling, not child: only the cover dims, the spinner stays opaque.
            BusyIndicator {
                id: refreshSpinner
                anchors.centerIn: art
                size: BusyIndicatorSize.Small
                running: PodcastStore.refreshingFeedId === feedId
            }

            Column {
                anchors {
                    left: art.right
                    leftMargin: Theme.paddingMedium
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                Label {
                    text: title
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.primaryColor
                    width: parent.width
                    truncationMode: TruncationMode.Fade
                }
                Label {
                    text: unplayedCount > 0
                        ? qsTr("%1 unplayed · %2 episodes").arg(unplayedCount).arg(episodeCount)
                        : qsTr("%1 episodes").arg(episodeCount)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                }
            }
        }
    }

    VerticalScrollDecorator {}
}
