# minichlink_bsd

A port of [`minichlink`](https://github.com/cnlohr/ch32fun) (the CH-LinkE
programmer for CH32V / CH32X / CH5xx chips) to **NetBSD** and **OpenBSD**.

The source lives in [`minichlink/`](minichlink/).  Build instructions, the
BSD-specific notes (in particular why the programmer must be attached to
`ugen(4)`), and usage are in [`minichlink/README.md`](minichlink/README.md).

Quick start on a BSD:

```sh
cd minichlink
gmake                 # GNU make, not the base-system make
```

If minichlink then reports *"Could not initialize any supported programmers"*
even though the CH-LinkE is plugged in, see the
[`ugen(4)` section](minichlink/README.md#the-programmer-must-be-attached-to-ugen4)
of the README.
