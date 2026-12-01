#!/bin/sh
#
# netbsd-force-ugen.sh - make the CH-LinkE usable with minichlink on NetBSD
#                        without rebooting.
#
# minichlink drives the CH-LinkE through libusb, and the NetBSD libusb backend
# can only talk to USB devices that are bound to the ugen(4) driver.  The
# CH-LinkE advertises a CDC/ACM ("modem") interface, so NetBSD binds
# umodem(4)/ucom(4) to it instead, ugen(4) never attaches and minichlink
# reports "Could not initialize any supported programmers".
#
# This script detaches umodem(4) from any attached programmer and asks the USB
# hubs to re-scan, so that ugen(4) takes over.  It needs root and has to be
# run again after every replug.
#
# The boot-time fix is cleaner if you can reboot: add
#
#     userconf=disable umodem*
#
# to /boot.cfg.  See README.md for details, including the kernel-config
# alternative.

if [ "$(id -u)" -ne 0 ]; then
	echo "netbsd-force-ugen.sh: must be run as root" >&2
	exit 1
fi

# A "parent child" listing of the device tree.  drvctl -l -t prints the whole
# tree; if it does not, fall back to dmesg.
tree=$(drvctl -l -t 2>/dev/null)
case "$tree" in
*umodem*) ;;
*) tree=$(dmesg 2>/dev/null) ;;
esac

modems=$(printf '%s\n' "$tree" | sed -n 's/.*\(umodem[0-9][0-9]*\).*/\1/p' | sort -u)
if [ -z "$modems" ]; then
	echo "No umodem(4) device found - is the programmer plugged in?" >&2
	echo "Check 'dmesg | tail' for a line such as:" >&2
	echo "    umodem0 at uhub2 port 3 configuration 1 interface 1" >&2
	exit 1
fi

# Detach umodem(4) (and its ucom(4) child) from any attached programmer.
for dev in $modems; do
	echo "detaching $dev"
	drvctl -d "$dev" 2>/dev/null || true
done

# Ask every USB hub to re-scan its device-level attachments, so ugen(4) can
# claim the device that umodem(4) just released.
for hub in $(printf '%s\n' "$tree" | sed -n 's/.*\(uhub[0-9][0-9]*\).*/\1/p' | sort -u); do
	echo "rescanning $hub"
	drvctl -r -a usbdevif "$hub" 2>/dev/null || true
done

echo
echo "Done.  Check 'dmesg' for a line such as:"
echo "    ugen0 at uhub2 port 3"
echo "If it is missing, try 'drvctl -r -a usbifif uhubN' for your hub,"
echo "or use the boot-time fix: add 'userconf=disable umodem*' to /boot.cfg."
