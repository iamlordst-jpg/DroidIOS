# iPhone 11: first kernel boot

Reported by the device owner on 2026-12-30. DroidShell run inside LiveContainer, without enabling JIT for the test.

```
DroidShell: kernel section 28775312 bytes
DroidShell: create returned 0
Darwin anonymous guest RAM: registered sparse descriptor token fd=9
Darwin anonymous guest RAM: reserved 234881024 suffix bytes plus 5341184 reserved-tail bytes in the 268435456-byte physical window; committed on demand and wired; direct-root=yes offset=33554432
UML: enabling 1 virtual CPUs
Darwin UML panic: VFS: Unable to mount root fs on "/dev/ubda" or unknown-block(98,0)
```

## Reading

- The Android kernel starts and runs on A13 with a 256 MiB guest.
- The panic is expected: the test disk is empty. A panic ends the app.
- Not yet shown: any guest userspace program, Android, graphics or JIT.
