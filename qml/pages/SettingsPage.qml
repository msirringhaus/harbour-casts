import QtQuick 2.0
import Sailfish.Silica 1.0
import harbour.hotpods 1.0

Page {
    id: page
    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: page.width

            PageHeader { title: qsTr("Settings") }

            SectionHeader { text: qsTr("Downloads") }

            // automaticCheck off: `checked` stays bound to the stored value.
            TextSwitch {
                automaticCheck: false
                checked: PodcastStore.autoDeleteFinished
                text: qsTr("Delete download when finished")
                description: qsTr("Remove the downloaded file once an episode has played to the end.")
                onClicked: PodcastStore.autoDeleteFinished = !checked
            }

            TextSwitch {
                automaticCheck: false
                checked: PodcastStore.autoQueueDownloads
                text: qsTr("Add downloads to the queue")
                description: qsTr("Downloaded episodes are added to the end of the queue.")
                onClicked: PodcastStore.autoQueueDownloads = !checked
            }
        }
        VerticalScrollDecorator {}
    }
}
