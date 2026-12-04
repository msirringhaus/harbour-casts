TARGET = harbour-hotpod

CONFIG += sailfishapp c++14

QT += core gui qml quick network sql multimedia concurrent

SOURCES += \
    src/artworkcache.cpp \
    src/episodesmodel.cpp \
    src/feedparser.cpp \
    src/harbour-hotpod.cpp \
    src/playercontroller.cpp \
    src/podcaststore.cpp \
    src/subscriptionsmodel.cpp

HEADERS += \
    src/artworkcache.h \
    src/episodesmodel.h \
    src/feedparser.h \
    src/playercontroller.h \
    src/podcaststore.h \
    src/subscriptionsmodel.h

DISTFILES += \
    qml/harbour-hotpod.qml \
    qml/cover/CoverPage.qml \
    qml/pages/MainPage.qml \
    qml/pages/EpisodesPage.qml \
    qml/pages/EpisodeNotesPage.qml \
    qml/pages/PlayerPage.qml \
    qml/pages/AddPodcastPage.qml \
    qml/pages/SettingsPage.qml \
    qml/components/PlaybackBar.qml \
    qml/components/SubscriptionsView.qml \
    qml/components/AllEpisodesView.qml \
    qml/components/QueueView.qml \
    qml/components/EpisodeListItem.qml \
    rpm/harbour-hotpod.changes.in \
    rpm/harbour-hotpod.changes.run.in \
    rpm/harbour-hotpod.profile \
    rpm/harbour-hotpod.spec \
    harbour-hotpod.desktop \
    icons/harbour-hotpod.svg

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

profile.files = rpm/harbour-hotpod.profile
profile.path = /etc/sailjail/applications
INSTALLS += profile
