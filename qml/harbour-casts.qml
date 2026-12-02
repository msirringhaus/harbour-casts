import QtQuick 2.0
import Sailfish.Silica 1.0
import Amber.Mpris 1.0
import harbour.casts 1.0
import "pages"

ApplicationWindow {
    initialPage: Component { MainPage { } }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: defaultAllowedOrientations

    // MPRIS: lock screen / "now playing" controls and headphone buttons.
    MprisPlayer {
        id: mpris

        readonly property string trackId: "/harbour/casts/episode/" + Player.episodeId

        function syncPosition() {
            position = Player.position;
            seeked(Player.position);
        }

        serviceName: "harbour-casts"
        identity: "Casts"

        canControl: true
        canPlay: Player.active
        canPause: Player.active
        canGoNext: Player.active     // = skip forward 10 s
        canGoPrevious: Player.active // = skip back 10 s
        canSeek: Player.active

        playbackStatus: Player.playing ? Mpris.Playing
                                       : (Player.active ? Mpris.Paused : Mpris.Stopped)
        rate: Player.playbackRate
        minimumRate: 0.5
        maximumRate: 2.0

        metaData {
            trackId: mpris.trackId
            title: Player.title
            contributingArtist: Player.feedTitle
            duration: Player.duration
        }

        onPlayRequested: if (!Player.playing) Player.togglePlay()
        onPauseRequested: Player.pause()
        onPlayPauseRequested: Player.togglePlay()
        onStopRequested: Player.stop()
        onNextRequested: { Player.skipForward(); syncPosition(); }
        onPreviousRequested: { Player.skipBackward(); syncPosition(); }
        onSeekRequested: { Player.seek(Math.max(0, Player.position + offset)); syncPosition(); }
        onSetPositionRequested: {
            if (trackId === mpris.trackId) {
                Player.seek(position);
                syncPosition();
            }
        }
        onRateRequested: Player.setPlaybackRate(rate)
        onPositionRequested: position = Player.position
    }
}
