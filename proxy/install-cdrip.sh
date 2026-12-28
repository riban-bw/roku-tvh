#!/bin/sh
# ai_comment: Installs automatic CD ripping. Run on the Pi with sudo, from this folder.
# ai_comment: The ripper runs as the user who ran sudo, or give one: sudo sh install-cdrip.sh <user>
set -e
RIP_USER=${1:-${SUDO_USER:-brian}}
DEST=/mnt/2TB_USB/audio/flac
apt-get install -y cdparanoia flac
usermod -aG cdrom "$RIP_USER"
install -D -m 755 cdrip.py /usr/local/lib/cd-rip/cdrip.py
sed "s/^User=.*/User=$RIP_USER/" cd-rip.service > /etc/systemd/system/cd-rip.service
cp 99-cd-rip.rules /etc/udev/rules.d/
systemctl daemon-reload
udevadm control --reload-rules
# ai_comment: create the music folder now, and check the ripper's user can write to it
if mountpoint -q /mnt/2TB_USB; then
    [ -d "$DEST" ] || install -d -o "$RIP_USER" "$DEST"
    runuser -u "$RIP_USER" -- test -w "$DEST" || echo "WARNING: $RIP_USER cannot write to $DEST"
else
    echo "WARNING: /mnt/2TB_USB is not mounted"
fi
echo "Installed. Insert a CD and follow it with: journalctl -fu cd-rip"
