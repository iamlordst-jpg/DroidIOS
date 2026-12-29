# DroidIOS feasibility report

Date: 2026-12-29. Based on public documentation and source. Nothing here has been run on an iPhone 11 by this project.

## Verdict
Android on recent iPhones is already demonstrated by [Kernarium/Andarium](https://github.com/imxieyi/Kernarium). On A13 it is **unproven**, and Andarium does not support it.

## What Kernarium is
- Mainline 6.18 Linux built as User-mode Linux, running natively inside the app.
- Guest userspace runs on a threaded interpreter, or optionally a JIT.
- Android guest: LineageOS 24 (Android 17).
- Graphics: guest Mesa, Virtio-GPU, virglrenderer, Zink, KosmicKrisp, Metal.
- License: GPL-2.0-or-later unless a file header says otherwise.

## A13 blockers
1. **Graphics.** KosmicKrisp requires Metal 4 (A14+). Andarium checks this and will not start the VM. Removing the check is not enough.
2. **Memory.** 4 GB device; Andarium gives Android at least 1.5 GiB, plus GPU and emulator memory. The Increased Memory Limit entitlement typically adds nothing at 4 GB. Must be measured.
3. **CPU.** No blocker found in the docs, but no A13 boot is confirmed.

## Graphics options for A13
| Option | For | Against |
| --- | --- | --- |
| virglrenderer on ANGLE (Metal) | UTM has shipped virgl with ANGLE on iOS | GLES only, likely about 3.0; no guest Vulkan; Android 17 untested |
| Zink on MoltenVK | Keeps the Zink design; guest Vulkan may be possible | Vulkan subset; untested on A13 |
| Software rendering | No Metal 4 needed | Very slow; bring-up only |

Plan: try ANGLE first, then MoltenVK. This is a hypothesis.

## iOS limits
- JIT needs an enabler such as StikDebug and a development-signed build; TestFlight and App Store builds cannot use it this way. The interpreter must always work.
- Apple removed Andarium from the App Store (guidelines 2.5.2 and 1.1).
- Free Apple ID signatures expire after 7 days.

## Architecture
Reuse Kernarium as the execution layer, with a small separate patch set.

| Module | Plan |
| --- | --- |
| Frontend and launcher | Start from Andarium's design |
| Kernel, CPU engines, memory | Kernarium |
| Android system image | Kernarium's prebuilt releases first |
| App runtime, APK install | Android's ART and package manager |
| Graphics | **New work: backend for non-Metal-4 GPUs** |
| Audio, input, storage, network, iOS integration | Kernarium |

Rejected: APK-to-iOS translation (not Android), a new userspace emulator (much more work), full-system emulation (slower).

Building the Android image needs a large x86_64 Linux machine; do not attempt it on standard GitHub runners.

## Licensing
- GPL-2.0-or-later: ship corresponding source with binaries and keep notices.
- Review each dependency's license (Linux, Mesa, virglrenderer, ANGLE, MoltenVK, LineageOS) before importing.
- Do not reuse Andarium's name or icons.

## Minimum viable components
Kernel and interpreter, virtual disk, display, touch, Android image.

## Roadmap
| Milestone | Exit test |
| --- | --- |
| M0: DroidProbe | iPhone 11 report recorded |
| M1: Kernarium builds in CI | A runtime framework builds |
| M2: Linux guest on A13 | A shell runs a command (**proves the execution architecture**) |
| M3: A13 graphics | A guest GL test draws |
| M4: Android boot | `sys.boot_completed=1`, launcher responds to touch |
| M5: APKs | Install and launch, including arm64 native |
| M6: Games | Measured frame rates and stability |

Stop rule: if memory cannot hold a 1.5 GiB guest plus overhead, reassess before M3.

## Test matrix (iPhone 11)
All not tested: DroidProbe, Metal 4 (expected: no), available memory, JIT attach, Linux boot, Android boot, APK launch.

## Sources
- https://github.com/imxieyi/Kernarium (README, docs/architecture.md, docs/graphics.md)
- https://github.com/imxieyi/Kernarium/wiki/Sideloading
- https://github.com/imxieyi/Kernarium/wiki/JIT
