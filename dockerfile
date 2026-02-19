
FROM ubuntu:22.04

ARG DEBIAN_FRONTEND=noninteractive
ENV TZ=Europe/London

# python version 3.13 (and possibly 3.14) has issues with numpy 1.26.4
ENV PYTHON_VERSION=3.12.9

ENV WINEARCH=win64
ENV WINEPREFIX=/opt/msvc/pfx

RUN mkdir -p "$WINEPREFIX"
RUN chmod -R 777 "/opt/msvc"

# ----------------------------------------------------------
# install wine, winetricks, weston,  python3, pip
# ----------------------------------------------------------

RUN dpkg --add-architecture i386

RUN apt-get update && \
    apt-get install -y wget

RUN apt-get update && apt-get install -y gnupg2

RUN set -x \
    && apt-get install --no-install-recommends -qfy software-properties-common rename \
    && wget -nv https://dl.winehq.org/wine-builds/winehq.key \
    && apt-key add winehq.key \
    && add-apt-repository 'https://dl.winehq.org/wine-builds/ubuntu/' \
    && apt-get update -qy

RUN wget -nc -P /etc/apt/sources.list.d/ https://dl.winehq.org/wine-builds/ubuntu/dists/jammy/winehq-jammy.sources

RUN apt-get update && \
    apt-get install -y winehq-staging python3 msitools python3-pip \
    ca-certificates winbind winetricks weston xinit libgl1-mesa-dev && \
    apt-get clean -y && \
    rm -rf /var/lib/apt/lists/*

# ----------------------------------------------------------
# install python and pip in wine
# ----------------------------------------------------------

RUN ln -s /usr/bin/wine /usr/local/bin/wine64
RUN wine wineboot --init && \
    while pgrep wineserver > /dev/null; do sleep 1; done

RUN set -x \
    && for msifile in `echo core dev exe lib path pip tcltk`; do \
    wget -nv "https://www.python.org/ftp/python/$PYTHON_VERSION/amd64/${msifile}.msi"; \
    wine64 msiexec /i "${msifile}.msi" /qb TARGETDIR=C:/Python; \
    rm ${msifile}.msi; \
    done \
    && cd $WINEPREFIX/drive_c/Python \
    && echo 'wine '\''C:\Python\python.exe'\'' "$@"' > /usr/bin/python \
    && echo 'wine '\''C:\Python\Scripts\easy_install.exe'\'' "$@"' > /usr/bin/easy_install \
    && echo 'wine '\''C:\Python\Scripts\pip.exe'\'' "$@"' > /usr/bin/pip \
    && echo 'wine '\''C:\Python\Scripts\pyinstaller.exe'\'' "$@"' > /usr/bin/pyinstaller \
    && echo 'wine '\''C:\Python\Scripts\pyupdater.exe'\'' "$@"' > /usr/bin/pyupdater \
    && echo 'assoc .py=PythonScript' | wine cmd \
    && echo 'ftype PythonScript=c:\Python\python.exe "%1" %*' | wine cmd \
    && while pgrep wineserver >/dev/null; do echo "Waiting for wineserver"; sleep 1; done \
    && chmod +x /usr/bin/python /usr/bin/easy_install /usr/bin/pip /usr/bin/pyinstaller /usr/bin/pyupdater \
    && rm -rf /tmp/.wine-*

# upgrade pip
RUN wine $WINEPREFIX/drive_c/Python/python.exe -m pip install --upgrade pip

# ----------------------------------------------------------
# install msvc dependencies in wine
# ----------------------------------------------------------

#RUN winetricks -f -q dotnet472
RUN winetricks -f -q dotnet40

WORKDIR /msvc-temp
RUN wget https://aka.ms/vs/17/release/vs_buildtools.exe

RUN wget https://aka.ms/vs/17/release/installer
RUN mv installer installer.zip
RUN mkdir -p "$WINEPREFIX/drive_c/Program Files (x86)/Microsoft Visual Studio/Installer"
RUN unzip installer.zip "Contents/*" -d "$WINEPREFIX/drive_c/Program Files (x86)/Microsoft Visual Studio/Installer"

RUN mkdir -p /tmp/.X11-unix

RUN XDG_RUNTIME_DIR="$HOME" weston --use-pixman --backend=headless-backend.so --xwayland & \
    DISPLAY=:0 wine vs_buildtools --wait --quiet --includeRecommended --includeOptional --add Microsoft.VisualStudio.Component.Windows11SDK.22000 --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Workload.MSBuildTools || true

RUN wget https://download.microsoft.com/download/A/E/7/AE743F1F-632B-4809-87A9-AA1BB3458E31/DXSDK_Jun10.exe
RUN XDG_RUNTIME_DIR="$HOME" weston --use-pixman --backend=headless-backend.so --xwayland & \
    DISPLAY=:1 wine DXSDK_Jun10.exe /S /O /U

# Ensure Win11 SDK is installed because sometimes vs buildtools just decide not to
#RUN wget https://download.microsoft.com/download/f/6/7/f673df4b-4df9-4e1c-b6ce-2e6b4236c802/windowssdk/winsdksetup.exe
# next line fails with error: winediag:nodrv_CreateWindow Application tried to create a window, but no driver could be loaded.
#RUN XDG_RUNTIME_DIR="$HOME" weston --use-pixman --backend=headless-backend.so --xwayland & \
#    DISPLAY=:2 wine winsdksetup.exe /features + /quiet /norestart

RUN rm -rf /msvc-temp
WORKDIR /

# install Microsoft Visual C++ Redistributable for Visual Studio 2017 dll files
# installs a bunch of dlls (ex. api-ms-win-core-console.l1-1-0.dll) which are required by pyinstaller and cx_freeze
ENV W_TMP="$WINEPREFIX/drive_c/windows/temp/_$0"
ENV W_SYSTEM64_DLLS="$WINEPREFIX/drive_c/windows/system32"
RUN set -x \
    && rm -f "$W_TMP"/* \
    && wget -P "$W_TMP" https://download.visualstudio.microsoft.com/download/pr/11100230/15ccb3f02745c7b206ad10373cbca89b/VC_redist.x64.exe \
    && cabextract -q --directory="$W_TMP" "$W_TMP"/VC_redist.x64.exe \
    && cabextract -q --directory="$W_TMP" "$W_TMP/a10" \
    && cabextract -q --directory="$W_TMP" "$W_TMP/a11" \
    && cd "$W_TMP" \
    && rename 's/_/\-/g' *.dll \
    && cp "$W_TMP"/*.dll "$W_SYSTEM64_DLLS"/

# ----------------------------------------------------------
# install pyinstaller and cx_freeze
# ----------------------------------------------------------

RUN wine $WINEPREFIX/drive_c/Python/python.exe -m pip install "pyinstaller==6.18.0"
RUN wine $WINEPREFIX/drive_c/Python/python.exe -m pip install "cx_freeze == 8.5.3"

WORKDIR /opt/msvc/pfx/drive_c/
