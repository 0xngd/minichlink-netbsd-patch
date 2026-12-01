# minichlink

A free, open mechanism to use the CH-LinkE $4 programming dongle for the CH32V003.

If on Linux, make sure to install the provided udev rules rule to `/etc/udev/rules.d/`.
This can be done by issuing `make install_udev_rules` as root. The makefile target will also tell the udev daemon to reload the new rules and re-evaluate them on already attached devices, essentially saving you a reboot/replug.

On Windows, if you need to you can install the WinUSB driver over the WCH interface 1.

The exe here is about 12kB and contains everything except for the libusb driver.  In Linux you need `libusb-1.0-dev`.

## Building on the BSDs

The Makefile uses GNU make syntax (`ifeq`/`$(shell ...)`), and the base system
`make` on the BSDs is BSD make, so use `gmake` (from pkgsrc/ports) rather than
`make`.

### NetBSD (pkgsrc)

```
pkgin install gmake pkgconf libhidapi libusb1
gmake
```

The Makefile detects NetBSD and picks up the `hidapi-netbsd` and
`libusb-1.0` pkg-config files automatically.

### OpenBSD (packages/ports)

```
doas pkg_add gmake pkgconf libhidapi libusb1
gmake
```

The Makefile detects OpenBSD and uses the `hidapi-libusb` and `libusb-1.0`
pkg-config files automatically.

Note: the OpenBSD `comms/libhidapi` port renames `hid_init()` to
`hidapi_hid_init()` so that it does not clash with the `hid_init()` symbol
exported by the base `usbhid(3)` library.  minichlink transparently maps the
name back in `hidapi.h`, so no source changes are needed on your side.

### The programmer must be attached to `ugen(4)`

This is the usual reason minichlink reports

    Error: Could not initialize any supported programmers

on a BSD even though the CH-LinkE is plugged in.

minichlink drives the CH-LinkE through `libusb`.  On NetBSD and OpenBSD the
`libusb` backend can **only** talk to a USB device that is bound to the
`ugen(4)` driver.  The CH-LinkE advertises a CDC/ACM ("USB modem") interface,
so the kernel binds `umodem(4)`/`ucom(4)` to it first; `ugen(4)` then never
attaches and `libusb` cannot see the device at all.

You can confirm this in `dmesg`.  Instead of a `ugenN at ...` line you will see
something like

    umodem0 at uhub2 port 3 configuration 1 interface 1
    umodem0: wch.cn (0x1a86) WCH-Link (0x8010), rev 1.10/2.18, addr 3, iclass 2/2
    umodem0: autoconfiguration error: Could not find data bulk in

#### NetBSD

The cleanest fix is to stop `umodem(4)` from claiming the device at boot.  Add
the following line to `/boot.cfg` and reboot:

    userconf=disable umodem*

(To try it once without editing the file, type `boot -c` at the boot prompt,
then `disable umodem*` and `quit`.)  Afterwards `dmesg` should show a
`ugen0 at uhub2 ...` line and minichlink will find the programmer.

Without rebooting you can also re-bind the device at runtime.  As root, with
the programmer plugged in and `umodem0` currently attached:

    drvctl -d umodem0
    drvctl -r -a usbdevif uhub2

Use the hub name from your own `dmesg` line (`uhub2` above).  If `drvctl -d`
reports `Device not configured`, the device is not attached at that moment -
replug it and check `dmesg | tail` first.  If `usbdevif` does not produce a
`ugen0 at ...` line, try `-a usbifif`.  The helper script
`netbsd-force-ugen.sh` runs both steps for you.

If you build your own kernel, you can instead add the following to your kernel
configuration and rebuild it:

    ugen* at uhub? vendor 0x1a86 product 0x8010 flags 1
    ugen* at uhub? vendor 0x1a86 product 0x8012 flags 1
    ugen* at uhub? vendor 0x4348 product 0x55e0 flags 1

`flags 1` makes `ugen(4)` attach with the highest priority, so it wins over
`umodem(4)`.  The three lines cover the CH-LinkE in RISC-V mode, in ARM mode
and in IAP mode.

#### OpenBSD

OpenBSD's `ugen(4)` has no per-device override, so `umodem(4)` has to be kept
away from the device.  Either build a kernel with `umodem` disabled, or apply
the third-party `ugenctl` kernel patch
(<https://github.com/mickaeltorres/openbsd_ugenctl>), which lets a chosen
device attach to `ugen(4)` instead of its specific driver.  See that project's
`README.md` for the exact procedure.

### Device permissions

On the BSDs there are no udev rules; access is granted through the ownership
and mode of the device nodes instead.  The CH-LinkE is reached through
`/dev/ugenN.00` (and the per-endpoint `/dev/ugenN.EE` nodes).  Depending on how
your system is set up you may need to run minichlink as root, or adjust the
ownership and mode of those nodes so your user can open them.

## Usage

```
Usage: minichlink [args]
 single-letter args may be combined, i.e. -3r
 multi-part args cannot.
 -3 Enable 3.3V
 -5 Enable 5V
 -t Disable 3.3V
 -f Disable 5V
 -u Clear all code flash - by power off (also can unbrick)
 -b Reboot out of Halt
 -e Resume from halt
 -a Place into Halt
 -D Configure NRST as GPIO
 -d Configure NRST as NRST
 -s [debug register] [value]
 -g [debug register]
 -w [binary image to write] [address, decimal or 0x, try0x08000000]
 -r [output binary image] [memory address, decimal or 0x, try 0x08000000] [size, decimal or 0x, try 16384]
   Note: for memory addresses, you can use 'flash' 'launcher' 'bootloader' 'option' 'ram' and say "ram+0x10" for instance
   For filename, you can use - for raw or + for hex.
 -T is a terminal. This MUST be the last argument.
```
 
