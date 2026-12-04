import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.hotpods 1.0

Page {
    id: page
    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            id: playerMenu
            // queueCount in the binding: re-evaluate on every queue change
            property bool queued: PodcastStore.queueCount >= 0
                                  && PodcastStore.isQueued(Player.episodeId)
            enabled: Player.episodeId > 0
            visible: enabled
            MenuItem {
                text: playerMenu.queued ? qsTr("Remove from queue") : qsTr("Add to queue")
                onClicked: playerMenu.queued ? PodcastStore.removeFromQueue(Player.episodeId)
                                         : PodcastStore.addToQueue(Player.episodeId)
            }
        }

        Column {
            id: column
            width: page.width
            spacing: Theme.paddingLarge

            PageHeader {
                title: Player.title.length > 0 ? Player.title : qsTr("Now playing")
                description: Player.feedTitle
                wrapMode: Text.Wrap
                descriptionWrapMode: Text.Wrap
            }

            Slider {
                id: seekSlider
                width: parent.width
                enabled: Player.duration > 0
                minimumValue: 0
                maximumValue: Player.duration > 0 ? Player.duration : 1
                value: seekSlider.pressed ? seekSlider.value : Player.position
                onPressedChanged: {
                    if (!seekSlider.pressed)
                        Player.seek(seekSlider.value)
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                text: Player.formatTime(Player.position) + " / " + Player.formatTime(Player.duration)
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
            }

            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingLarge

                Item {
                    width: Theme.itemSizeMedium
                    height: width
                    Icon {
                        id: backIcon
                        anchors.centerIn: parent
                        source: "image://theme/icon-m-10s-back"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Player.skipBackward()
                    }
                }

                Item {
                    width: Theme.itemSizeMedium
                    height: width
                    Icon {
                        id: playIcon
                        anchors.centerIn: parent
                        source: Player.playing ? "image://theme/icon-m-pause" : "image://theme/icon-m-play"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Player.togglePlay()
                    }
                }

                Item {
                    width: Theme.itemSizeMedium
                    height: width
                    Icon {
                        id: fwdIcon
                        anchors.centerIn: parent
                        source: "image://theme/icon-m-10s-forward"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Player.skipForward()
                    }
                }

                Item {
                    width: Theme.itemSizeMedium
                    height: width
                    Icon {
                        id: stopIcon
                        anchors.centerIn: parent
                        source: "image://theme/icon-m-stop"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: Player.stop()
                    }
                }
            }

            SectionHeader { text: qsTr("Show notes") }

            BackgroundItem {
                width: page.width
                height: showNotesPreview.height + 2 * Theme.paddingMedium
                enabled: Player.episodeId > 0
                onClicked: {
                    PodcastStore.openEpisodeNotes(Player.episodeId);
                    pageStack.push(Qt.resolvedUrl("EpisodeNotesPage.qml"));
                }

                Label {
                    id: showNotesPreview
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    wrapMode: Text.WordWrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: Player.episodeId > 0
                        ? PodcastStore.episodeDescription(Player.episodeId)
                        : qsTr("No episode selected")
                }
            }

            ComboBox {
                id: speedBox
                property var rates: [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                width: parent.width
                label: qsTr("Speed")
                menu: ContextMenu {
                    Repeater {
                        model: speedBox.rates
                        MenuItem {
                            text: modelData.toFixed(2) + "×"
                            onClicked: Player.setPlaybackRate(modelData)
                        }
                    }
                }
                // Set once: ComboBox overwrites currentIndex on selection, and
                // speed only changes from here.
                Component.onCompleted: {
                    for (var i = 0; i < rates.length; ++i)
                        if (Math.abs(Player.playbackRate - rates[i]) < 0.01)
                            currentIndex = i;
                }
            }

            ComboBox {
                id: sleepBox
                property var minutes: [0, 15, 30, 45, 60]
                function sync() { currentIndex = Math.max(0, minutes.indexOf(Player.sleepMinutes)); }
                width: parent.width
                label: qsTr("Sleep timer")
                description: Player.sleepRemainingSec > 0
                    ? qsTr("%1 remaining").arg(Player.formatTime(Player.sleepRemainingSec * 1000))
                    : ""
                menu: ContextMenu {
                    Repeater {
                        model: sleepBox.minutes
                        MenuItem {
                            text: modelData === 0 ? qsTr("Off") : qsTr("%1 min").arg(modelData)
                            onClicked: Player.setSleepMinutes(modelData)
                        }
                    }
                }
                Component.onCompleted: sync()
                // The timer resets itself to 0 when it fires.
                Connections {
                    target: Player
                    onSleepMinutesChanged: sleepBox.sync()
                }
            }

            Item { width: 1; height: Theme.paddingLarge }
        }
        VerticalScrollDecorator {}
    }
}
