# DroidIOS

An open-source effort to run a real Android environment inside an iOS app.

**Status: research stage. DroidIOS does not run Android yet.**

- [Feasibility report, architecture and roadmap](docs/feasibility.md)
- `probe/`: DroidProbe, a diagnostic app that measures what a device allows

## Build DroidProbe

1. Open **Actions**, then **Build DroidProbe**, then **Run workflow**.
2. Download the `DroidProbe-ipa` artifact from the finished run and unzip it.
3. Sideload `DroidProbe-unsigned.ipa` (your signing tool signs it).
4. Run it, tap **Copy report**, and record the result.

## License

Proposed: GPL-2.0-or-later, to stay compatible with Kernarium. No third-party code is in this repository yet. A `LICENSE` file must be added before any is imported.
