# Attribution — upstream integration

- `tm_inflate.cpp` is adapted from [sp00nznet/twistedmetal](https://github.com/sp00nznet/twistedmetal), source `src/tm_inflate.cpp`. Copyright (c) 2026 Ned Heller / sp00nznet. **MIT License**. The source's captured-game-data selftest was removed and replaced by synthetic-fixture tests; the decoder is **not** linked to a game.
- `franklin_taskset_probe.c` and `franklin_taskset_contract.json` originate from [franklincg/twisted-metal-2012-ps3-native-port](https://github.com/franklincg/twisted-metal-2012-ps3-native-port), source `labs/taskset_layout/probe.c` and `contracts/taskset_layout.json`. Copyright (c) 2026 Franklin Wilster and contributors. **MIT License**. This is a host-only synthetic layout diagnostic, **not** a production SPURS scheduler.

The above software is provided under the MIT License, with permission to use, modify, and redistribute it provided the copyright and permission notices are retained. Full MIT license text: https://opensource.org/license/mit/

No original game executable, decrypted commercial asset, key, firmware, full lifted-game output or generated runtime binary is included. Upstream projects are independent and do not endorse this fork.

- `src/tm_inflate_fast.cpp` originates in the user-provided Calypso source (archive revision `89c066c2de3cec071644d2294c1e733bcefdc1a1`), from `twistedmetal/src/tm_inflate_fast.cpp`. Retained MIT notices: [Calypso](LICENSE-Calypso-MIT.txt) and [twistedmetal](LICENSE-twistedmetal-MIT.txt). It is now linked to the native game inflater, with the existing decoder as fallback. No performance or gameplay claim is established by the synthetic tests.
