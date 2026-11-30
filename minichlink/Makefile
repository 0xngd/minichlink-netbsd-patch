TOOLS:=minichlink minichlink.so

# Allow the compiler to be overridden (e.g. `make CC=clang`).  The default is
# gcc, except on OpenBSD where the base system no longer ships gcc (it is
# switched to cc below).
ifeq ($(origin CC),default)
CC := gcc
endif

CFLAGS:=-O0 -g3 -Wall -Wno-unused-function -DCH32V003 -I. -DMINICHLINK
C_S:=minichlink.c pgm-wch-linke.c pgm-wch-isp.c pgm-esp32s2-ch32xx.c nhc-link042.c ardulink.c serial_dev.c pgm-b003fun.c minichgdb.c chips.c ch5xx.c
H_S:=cmdserver.h funconfig.h hidapi.h libusb.h microgdbstub.h minichlink.h serial_dev.h terminalhelp.h chips.h ch5xx.h

# General Note: To use with GDB, gdb-multiarch
# gdb-multilib {file}
# target remote :2345

CFLAGS_WINDOWS:=-Os -s -Wall -D_WIN32_WINNT=0x0600 -I. -Wall -DCH32V003 -DMINICHLINK
LDFLAGS_WINDOWS:=-L. -lpthread -lusb-1.0 -lsetupapi -lws2_32
ifeq ($(OS),Windows_NT)
	RM = del /Q
	HASHTOOL:=powershell -NoProfile -ExecutionPolicy Bypass -File win_version.ps1
	TOOLS:=minichlink.exe
else
	RM = rm -f
	OS_NAME := $(shell uname -s | tr A-Z a-z)
	SHASUM:=$(shell which shasum 2>/dev/null)
	ifeq (, $(SHASUM))
		SHASUM:=$(shell which sha1sum 2>/dev/null)
	endif
	# BSDs may ship neither shasum nor sha1sum; fall back to sha1(1).
	ifeq (, $(SHASUM))
		SHASUM:=$(shell which sha1 2>/dev/null)
	endif
	ifeq ($(OS_NAME),linux)
		LDFLAGS:=-lpthread -lusb-1.0 -ludev
	endif
	ifeq ($(OS_NAME),darwin)
		# Use ARCH flag (e.g. x86_64 or arm64) if given externally, otherwise empty
		ifdef ARCH
			ARCHFLAG := -arch $(ARCH)
		else
			ARCHFLAG :=
		endif
		# Use custom libusb includes/libs if provided, otherwise pkg-config will find it
		ifeq ($(strip $(LIBUSB_INCS)),)
			LIBUSB_INCS := $(shell pkg-config --cflags libusb-1.0)
		endif
		ifeq ($(strip $(LIBUSB_LIBS)),)
			LIBUSB_LIBS := $(shell pkg-config --libs libusb-1.0)
		endif

		LDFLAGS := -lpthread -framework CoreFoundation -framework IOKit -framework Security $(LIBUSB_LIBS)
		CFLAGS := $(ARCHFLAG) -O0 -Wall -Wno-asm-operand-widths -Wno-deprecated-declarations -Wno-deprecated-non-prototype -D__MACOSX__ -DMINICHLINK -DCH32V003 -I. $(LIBUSB_INCS)
	endif
	ifeq ($(OS_NAME),netbsd)
		# use pkgsrc/comms/libhidapi
		LIBHIDAPI_INCS := $(shell pkg-config --cflags hidapi-netbsd)
		LIBHIDAPI_LIBS := $(shell pkg-config --libs hidapi-netbsd)
		# use pkgsrc/devel/libusb1
		LIBUSB_INCS := $(shell pkg-config --cflags libusb-1.0)
		LIBUSB_LIBS := $(shell pkg-config --libs libusb-1.0)

		INCS := $(LIBHIDAPI_INCS) $(LIBUSB_INCS)
		LDFLAGS := -lpthread $(LIBHIDAPI_LIBS) $(LIBUSB_LIBS)
	endif
	ifeq ($(OS_NAME),openbsd)
		# OpenBSD's base toolchain is clang, available as cc(1).
		ifeq ($(CC),gcc)
			CC := cc
		endif
		# use ports/comms/libhidapi (only ships hidapi-libusb.pc)
		LIBHIDAPI_INCS := $(shell pkg-config --cflags hidapi-libusb)
		LIBHIDAPI_LIBS := $(shell pkg-config --libs hidapi-libusb)
		# use ports/devel/libusb1
		LIBUSB_INCS := $(shell pkg-config --cflags libusb-1.0)
		LIBUSB_LIBS := $(shell pkg-config --libs libusb-1.0)

		INCS := $(LIBHIDAPI_INCS) $(LIBUSB_INCS)
		# -liconv must follow the pkg-config -L flags: OpenBSD's iconv
		# lives in the converters/libiconv port under /usr/local/lib.
		LDFLAGS := -lpthread $(LIBHIDAPI_LIBS) $(LIBUSB_LIBS) -liconv
	endif
	ifeq ($(OS_NAME),freebsd)
		# use ports/comms/hidapi
		LIBHIDAPI_INCS := $(shell pkg-config --cflags hidapi)
		LIBHIDAPI_LIBS := $(shell pkg-config --libs hidapi)
		# use system libusb1
		LIBUSB_INCS := $(shell pkg-config --cflags libusb-1.0)
		LIBUSB_LIBS := $(shell pkg-config --libs libusb-1.0)

		INCS := $(LIBHIDAPI_INCS) $(LIBUSB_INCS)
		LDFLAGS := -liconv -lpthread $(LIBHIDAPI_LIBS) $(LIBUSB_LIBS)
	endif
endif
ifeq ($(OS),Windows_NT)
VERSION:=$(shell $(HASHTOOL) combined $(C_S) $(H_S) Makefile)
else ifeq (, $(SHASUM))
VERSION:=unknown
else
VERSION:=$(shell $(SHASUM) $(C_S) $(H_S) Makefile | $(SHASUM) | head -c 40)
endif

all : $(TOOLS)

# will need mingw-w64-x86-64-dev gcc-mingw-w64-x86-64
minichlink.exe : $(C_S) $(H_S) Makefile
	x86_64-w64-mingw32-gcc -o $@ $(C_S) $(LDFLAGS_WINDOWS) $(CFLAGS_WINDOWS) -DVERSION=\"$(VERSION)\"

minichlink : $(C_S) $(H_S) Makefile
	$(CC) -o $@ $(C_S) $(LDFLAGS) $(CFLAGS) $(INCS) -DVERSION=\"$(VERSION)\"

minichlink.so : $(C_S) $(H_S) Makefile
	$(CC) -o $@ $(C_S) $(LDFLAGS) $(CFLAGS) $(INCS) -shared -fPIC

minichlink.dll : $(C_S) $(H_S) Makefile
	x86_64-w64-mingw32-gcc -o $@ $(C_S) $(LDFLAGS_WINDOWS) $(CFLAGS_WINDOWS) $(INCS) -shared -DMINICHLINK_AS_LIBRARY

install_udev_rules :
	cp 99-minichlink.rules /etc/udev/rules.d/
	udevadm control --reload
	udevadm trigger

inspect_bootloader : minichlink
	./minichlink -r test.bin launcher 0x780
	riscv64-unknown-elf-objdump -S -D test.bin -b binary -m riscv:rv32 | less

clean :
	-$(RM) $(TOOLS) minichlink.exe

hash :
ifeq ($(OS),Windows_NT)
	$(HASHTOOL) full $(C_S) $(H_S) Makefile > version
else ifeq (, $(SHASUM))
	echo unknown > version
else
	echo $(VERSION) > version
	$(SHASUM) $(C_S) $(H_S) Makefile >> version
endif