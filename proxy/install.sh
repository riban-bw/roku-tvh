#!/bin/sh
# Installs the proxy as a service that starts at boot. Run on the Pi with sudo,
# from the folder holding tvh_proxy.py and tvh-mpeg2-proxy.service.
set -e
cp tvh-mpeg2-proxy.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now tvh-mpeg2-proxy.service
systemctl --no-pager status tvh-mpeg2-proxy.service | head -5
