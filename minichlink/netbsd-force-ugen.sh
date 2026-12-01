#!/bin/sh
#
# netbsd-force-ugen.sh - make the CH-LinkE usable with minichlink on NetBSD.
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
# For a permanent fix add the following to your kernel configuration and
# rebuild the kernel:
#
#     ugen* at uhub? vendor 0x1a86 product 0x8010 flags 1
#     ugen* at uhub? vendor 0x1a86 product 0x8012 flags 1
#     ugen* at uhub? vendor 0x4348 product 0x55e0 flags 1
#
# (RISC-V mode, ARM mode and IAP mode respectively.)

if [ "$(id -u)" -ne 0 ]; then
	echo "netbsd-force-ugen.sh: must be run as root" >&2
	exit 1
fi

tree=$(drvctl -l -t 2>/dev/null)

# Detach umodem(4) (and its ucom(4) child) from any attached programmer.
for dev in $(printf '%s\n' "$tree" | sed -n 's/.*\(umodem[0-9][0-9]*\).*/\1/p' | sort -u); do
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
echo "and then run minichlink (as root, or with /dev/ugen* made accessible)."
