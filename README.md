# ch32fun / minichlink — NetBSD patch

[`netbsd.patch`](netbsd.patch) adds **NetBSD** support to
[`minichlink`](https://github.com/cnlohr/ch32fun) (the CH-LinkE programmer for
CH32V / CH32X / CH5xx chips) from
[`ch32fun`](https://github.com/cnlohr/ch32fun), so you do not have to run a
fork.  It applies to upstream `ch32fun` and touches only the `minichlink/`
directory.  Only NetBSD is handled for now.

Use [`apply-netbsd.sh`](apply-netbsd.sh) rather than a plain `git apply`: it
re-applies the patch as a 3-way merge, so it keeps working when upstream moves
lines around (see [step 2](#2-apply-the-patch)).

---

## 1. Install the prerequisites

Everything comes from pkgsrc, installed with `pkgin`:

| pkgin name | pkgsrc path | Why |
| --- | --- | --- |
| `gmake` | `devel/gmake` | GNU make.  The base-system `make` is bmake; the ch32fun/minichlink Makefiles need GNU make. |
| `pkgconf` | `devel/pkgconf` | provides the `pkg-config` command used to locate the libraries below |
| `libusb1` | `devel/libusb1` | libusb-1.0 — the transport minichlink uses to talk to the CH-LinkE |
| `libhidapi` | `comms/libhidapi` | hidapi; on NetBSD it installs the `hidapi-netbsd.pc` file the Makefile asks for |
| `cross-riscv64-none-elf-binutils` | `cross/riscv64-none-elf-binutils` | bare-metal RISC-V binutils (`objcopy`, `objdump`, ...) |
| `cross-riscv64-none-elf-gcc` | `cross/riscv64-none-elf-gcc` | bare-metal RISC-V GCC + newlib — builds the firmware |

```sh
pkgin install gmake pkgconf libusb1 libhidapi \
    cross-riscv64-none-elf-binutils cross-riscv64-none-elf-gcc
```

If `pkgin` has no prebuilt `cross-riscv64-none-elf-*` package for your release,
build it from pkgsrc instead (this is a big build):

```sh
cd /usr/pkgsrc/cross/riscv64-none-elf-binutils && make install
cd /usr/pkgsrc/cross/riscv64-none-elf-gcc      && make install
```

### About `cross-riscv64-none-elf-gcc`

The RISC-V toolchain is installed under its own prefix,
`/usr/pkg/cross-riscv64-none-elf/bin/`, so the binaries are
`riscv64-none-elf-gcc`, `riscv64-none-elf-objcopy`, etc.  You do **not** need
to add anything to `PATH`: ch32fun already looks for exactly this location.
From `ch32fun/ch32fun.mk`:

```make
else ifeq ($(OS_NAME),netbsd)
    # assume using pkgsrc/cross/riscv64-none-elf-gcc and
    # pkgsrc/cross/riscv64-none-elf-binutils
    PKGSRC_LOCALBASE ?= /usr/pkg
    ifneq ($(wildcard $(PKGSRC_LOCALBASE)/cross-riscv64-none-elf/bin/riscv64-none-elf-gcc),)
        PREFIX_DEFAULT := $(PKGSRC_LOCALBASE)/cross-riscv64-none-elf/bin/riscv64-none-elf
    endif
endif
```

So once the pkgsrc packages are installed, `gmake` picks them up
automatically.  If your toolchain lives somewhere else, override the prefix:

```sh
gmake PREFIX=/opt/riscv/bin/riscv64-none-elf
```

(The `PREFIX` is the tool name prefix, not a path to `bin`; ch32fun appends
`-gcc`, `-objcopy`, ... itself.)

---

## 2. Apply the patch

```sh
git clone https://github.com/cnlohr/ch32fun.git
cd ch32fun
/path/to/apply-netbsd.sh .
```

`apply-netbsd.sh` is a thin wrapper around `git apply --3way`, and falls back
to `patch -p1 --fuzz=3` when you are not inside a git checkout.  It is safe to
run more than once (it detects an already-applied patch).

If you would rather do it by hand:

```sh
git apply --3way netbsd.patch     # preferred
# or, without git:
patch -p1 --fuzz=3 < netbsd.patch
```

The patch changes:

- `Makefile` — allow `CC=` overrides, and fall back to `sha1(1)` for the version hash
- `cmdserver.h`, `microgdbstub.h` — include `<netinet/in.h>` on NetBSD
- `serial_dev.h` — default serial port `/dev/ttyU0`
- `minichlink.c` — the udev/`plugdev` hint is Linux-only
- `os_generic.h` — include `<stdint.h>`
- `pgm-wch-linke.c` — explain the `umodem(4)`/`ugen(4)` problem when no programmer is found
- `netbsd-force-ugen.sh` — re-bind the programmer to `ugen(4)` without rebooting
- `netbsd-devpubd-hook.sh` — `devpubd(8)` hook so the `ugen(4)` nodes are owned by your user
- `README.md` — NetBSD section

### Staying compatible with new ch32fun versions

A unified diff only applies while the lines around each change still look the
way they did when the patch was generated.  To be more forgiving, `git apply
--3way` (what the script uses) stores the git blob hashes of the "before" and
"after" files inside the patch and reconstructs a 3-way merge from them, so the
patch usually still applies after upstream has moved lines around or edited
neighbouring code.  It only leaves conflict markers when upstream rewrote the
very lines this patch touches — then resolve them and run `git add minichlink`.

For this to work, clone the **full** ch32fun history (a normal `git clone`,
not `--depth 1`), so the "before" blobs are present.

To refresh the patch against a newer base (optional, so future applies have a
fresher starting point):

```sh
cd ch32fun
/path/to/apply-netbsd.sh .
# resolve any conflicts, then save the result as the new patch:
git diff HEAD > /path/to/netbsd.patch
```

---

## 3. Build minichlink

```sh
cd minichlink
gmake
```

This produces `minichlink` (and `minichlink.so`).

---

## 4. Make the programmer usable

This is the part people trip over.  On NetBSD `libusb` can only talk to a USB
device that is bound to the **`ugen(4)`** driver.  The CH-LinkE advertises a
CDC/ACM ("USB modem") interface, so NetBSD binds `umodem(4)`/`ucom(4)` to it
first and `ugen(4)` never attaches.  `dmesg` shows

```
umodem0 at uhub2 port 3 configuration 1 interface 1
```

instead of `ugen0 at ...`, and minichlink reports *"Could not initialize any
supported programmers"*.

Stop `umodem(4)` from claiming the device by adding this line to `/boot.cfg` and
rebooting:

```
userconf=disable umodem*
```

(To try it once without editing the file, type `boot -c` at the boot prompt,
then `disable umodem*` and `quit`.)  If you cannot reboot, run the bundled
helper as root — it detaches `umodem(4)` and re-scans the USB hubs:

```sh
doas ./minichlink/netbsd-force-ugen.sh
```

Afterwards `dmesg` should show a `ugen0 at ...` line.

### Running without root

By default `/dev/ugenN.00` is created `crw------- root:wheel`, and libusb opens
it read/write, so minichlink normally needs root.  Hand the node to your user:

```sh
doas chown "$USER" /dev/ugen*.*
```

`/dev` is a persistent filesystem on NetBSD and the node is only created when
it is missing, so the ownership survives reboots and replugging.  To reapply it
automatically on every attach, install the bundled `devpubd(8)` hook:

```sh
doas cp minichlink/netbsd-devpubd-hook.sh /libexec/devpubd-hooks/20-ugen-perms
doas chmod 755 /libexec/devpubd-hooks/20-ugen-perms
# then edit /libexec/devpubd-hooks/20-ugen-perms and set UGEN_OWNER
```

---

## 5. Build and flash the firmware

From an example directory:

```sh
cd examples/blink
gmake            # == gmake cv_flash
```

`gmake` builds `blink.bin` with the pkgsrc RISC-V toolchain and flashes it via
`minichlink`.  Other useful targets: `gmake monitor`, `gmake unbrick`,
`gmake clean`.

---

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `Could not initialize any supported programmers` | NetBSD bound `umodem(4)`; see step 4 |
| `libusb_open()` / permission denied | `chown` the node or install the devpubd hook (step 4) |
| `riscv64-none-elf-gcc: not found` | install the `cross-riscv64-none-elf-*` pkgsrc packages (step 1) |
| `gmake: command not found` | install `devel/gmake` |
| `pkg-config ... hidapi-netbsd` fails | install `comms/libhidapi` |
| patch does not apply / `.rej` files | use `./apply-netbsd.sh` (3-way merge) or `patch -p1 --fuzz=3`; resolve conflicts by hand |

Upstream already knows about NetBSD in a few places (for example the `netbsd`
branch of the minichlink Makefile, which uses `hidapi-netbsd`); the patch only
adds what was missing.

The full list of changed files is in [`netbsd.patch`](netbsd.patch).
