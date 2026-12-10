#!/bin/sh
# Installs the proxy as a service that starts at boot. Run on the Pi with sudo,
# from the folder holding tvh_proxy.py, dvd.py and tvh-mpeg2-proxy.service.
set -e
# DVD playback: libdvdnav, plus libdvdcss for encrypted discs (libdvd-pkg
# downloads and builds it; it is in Debian's contrib section)
export DEBIAN_FRONTEND=noninteractive
if ! dpkg -s libdvdnav4 libdvd-pkg >/dev/null 2>&1; then
    apt-get install -y libdvdnav4 libdvd-pkg
fi
if ! ls /usr/lib/*/libdvdcss.so.2 >/dev/null 2>&1; then
    dpkg-reconfigure libdvd-pkg   # builds and installs libdvdcss2
fi
# the service's user reads the drive (/dev/sr0)
usermod -aG cdrom brian
cp tvh-mpeg2-proxy.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable tvh-mpeg2-proxy.service
systemctl restart tvh-mpeg2-proxy.service
systemctl --no-pager status tvh-mpeg2-proxy.service | head -5
