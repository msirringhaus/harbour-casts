import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0
import Nemo.Notifications 1.0
import harbour.casts 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    Connections {
        target: PodcastStore
        onError: function(message) {
            notification.text = message;
            notification.publish();
        }
        onQueueChanged: tabModel.setProperty(2, "count", PodcastStore.queueCount)
    }

    ListModel {
        id: tabModel
        ListElement { title: qsTr("Subscriptions"); count: 0 }
        ListElement { title: qsTr("Episodes"); count: 0 }
        ListElement { title: qsTr("Queue"); count: 0 }
    }

    Component.onCompleted: tabModel.setProperty(2, "count", PodcastStore.queueCount)

    Notification {
        id: notification
        appIcon: "image://theme/icon-m-browser-alert"
        previewBody: ""
    }

    TabView {
        id: tabView
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: playbackBar.top // PlaybackBar has height 0 when hidden
        }

        header: TabBar { model: tabModel }

        model: [subscriptionsComponent, episodesComponent, queueComponent]

        // Each TabItem needs `flickable` pointing at a list with a PullDownMenu:
        // only then does it extend behind the tab bar and report its scroll offset,
        // so TabView slides the bar down and the menu opens above it.
        // The list `header` spacer keeps row 0 clear of the tab bar. If a view gets
        // its own header later, it must keep this spacer at its top (not topMargin,
        // which would offset contentY and push the tab bar down at rest).
        Component {
            id: tabSpacer
            Item { width: 1; height: tabView.tabBarHeight }
        }

        Component {
            id: subscriptionsComponent
            TabItem {
                flickable: view
                SubscriptionsView {
                    id: view
                    anchors.fill: parent
                    header: tabSpacer
                }
            }
        }

        Component {
            id: episodesComponent
            TabItem {
                flickable: view
                AllEpisodesView {
                    id: view
                    anchors.fill: parent
                    header: tabSpacer
                }
            }
        }

        Component {
            id: queueComponent
            TabItem {
                flickable: view
                QueueView {
                    id: view
                    anchors.fill: parent
                    header: tabSpacer
                }
            }
        }
    }

    PlaybackBar {
        id: playbackBar
        anchors.bottom: parent.bottom
        onOpenPlayer: pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
    }
}
