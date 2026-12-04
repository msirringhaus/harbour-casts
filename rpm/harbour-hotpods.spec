Name:       harbour-hotpods

Summary:    Native podcast player for Sailfish OS
Version:    2.0.0
Release:    1
License:    BSD-3-Clause
URL:        https://github.com/msirringhaus/harbour-casts
Source0:    %{name}-%{version}.tar.bz2
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   amber-qml-plugin-mpris
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(Qt5Sql)
BuildRequires:  pkgconfig(Qt5Multimedia)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  desktop-file-utils

%description
HotPods is a native podcast player for Sailfish OS. Subscribe via RSS URL
or OPML import, browse all episodes in one chronological list, stream or
download episodes, read show notes, and keep a priority queue that plays
the next episode automatically. Includes playback speed, a sleep timer,
lock screen and headset controls, and resumes where you left off.
Fork of harbour-casts.


%prep
%setup -q -n %{name}-%{version}

%build

%qmake5 

%make_build


%install
%qmake5_install


desktop-file-install --delete-original       \
  --dir %{buildroot}%{_datadir}/applications             \
   %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_sysconfdir}/sailjail/applications/harbour-hotpods.profile
%{_datadir}/icons/hicolor/*/apps/%{name}.png
