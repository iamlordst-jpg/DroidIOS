# iPhone 11 (iPhone12,1), DroidProbe 1

Reported by the device owner on 2026-12-29.

```
OS: Version 27.0 (Build 24A435)
CPU cores: 6
Page size: 16384
FEAT_LSE2: 1
FEAT_I8MM: 0
Physical memory MiB: 3851
Available to this app MiB: 2338
Largest reservation OK, GiB: 64
get-task-allow: true
Debugger attached (needed for JIT): false without StikDebug, true with it
GPU: Apple A13 GPU
Apple6: true
Apple7: false
Metal 3: false
Metal 4: false
BC textures: false
```

## Reading

- M0 is complete: DroidProbe builds, installs and runs.
- Metal 4 is absent, so the Andarium graphics path cannot be used.
- 2338 MiB against a 1536 MiB minimum guest leaves 802 MiB for everything else. Tight.
- StikDebug attaches. Allocating and executing JIT code is not yet tested.
