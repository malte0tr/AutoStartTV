# Fertig exportiertes Spiel verpacken (Aufruf ueber tools/build.sh)
%global debug_package %{nil}
%global __strip /bin/true
%global __brp_strip %{nil}
%global _build_id_links none
%global _binary_payload w19.zstdio
%global app u6-stadtbahnsimulator
%global appdir /usr/lib64/%{app}

Name:           %{app}
Version:        %{u6ver}
Release:        1
Summary:        Stadtbahnsimulator U6 Gerlingen - Feuerbach Bahnhof (Stuttgart, DT 8.4)
License:        LicenseRef-Unspecified AND ODbL-1.0 AND MIT AND CC0-1.0
URL:            https://github.com/malte0tr/AutoStartTV
ExclusiveArch:  x86_64
AutoReqProv:    no
# Godot laedt diese Bibliotheken zur Laufzeit
Requires:       glibc
Requires:       libGL.so.1()(64bit)
Requires:       libEGL.so.1()(64bit)
Requires:       libX11.so.6()(64bit)
Requires:       libXcursor.so.1()(64bit)
Requires:       libXext.so.6()(64bit)
Requires:       libXi.so.6()(64bit)
Requires:       libXinerama.so.1()(64bit)
Requires:       libXrandr.so.2()(64bit)
Requires:       libXrender.so.1()(64bit)
Requires:       libxkbcommon.so.0()(64bit)
Requires:       libwayland-client.so.0()(64bit)
Requires:       libwayland-cursor.so.0()(64bit)
Requires:       libwayland-egl.so.1()(64bit)
Requires:       libfontconfig.so.1()(64bit)
Requires:       libpulse.so.0()(64bit)
Requires:       libasound.so.2()(64bit)
Recommends:     mesa-dri-drivers
Recommends:     hicolor-icon-theme

%description
Fahrsimulator fuer die Stuttgarter Stadtbahnlinie U6 zwischen Gerlingen und
Feuerbach Bahnhof mit dem Fahrzeug DT 8.4. Gleislage, Tunnel, Bruecken,
Bahnsteige, Strassen und Gebaeude stammen aus OpenStreetMap/Overture Maps,
die Hoehen aus einem offenen Hoehenmodell. Mit deutschen Haltestellenansagen.
Kein offizielles Produkt der Stuttgarter Strassenbahnen AG.

%install
rm -rf %{buildroot}
install -Dm755 %{u6src}/build/export/%{app}      %{buildroot}%{appdir}/%{app}
install -Dm644 %{u6src}/build/export/%{app}.pck  %{buildroot}%{appdir}/%{app}.pck
install -Dm755 %{u6src}/packaging/%{app}.sh      %{buildroot}/usr/bin/%{app}
install -Dm644 %{u6src}/packaging/%{app}.desktop %{buildroot}/usr/share/applications/%{app}.desktop
install -Dm644 %{u6src}/game/icon.png            %{buildroot}/usr/share/icons/hicolor/256x256/apps/%{app}.png
install -Dm644 %{u6src}/README.md                %{buildroot}/usr/share/doc/%{app}/README.md
install -Dm644 %{u6src}/packaging/u6-strecke.kml %{buildroot}/usr/share/doc/%{app}/u6-strecke.kml
install -Dm644 %{u6src}/packaging/LIZENZEN.md    %{buildroot}/usr/share/licenses/%{app}/LIZENZEN.md

%files
%defattr(-,root,root,-)
%dir %{appdir}
%{appdir}/*
/usr/bin/%{app}
/usr/share/applications/%{app}.desktop
/usr/share/icons/hicolor/256x256/apps/%{app}.png
%dir /usr/share/doc/%{app}
%doc /usr/share/doc/%{app}/*
%dir /usr/share/licenses/%{app}
/usr/share/licenses/%{app}/LIZENZEN.md
