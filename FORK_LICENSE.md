# Fork Licensing Notice (AGPL-3.0-only + Commercial Dual-Licensing)

Copyright 2026 Peter Marreck / Mecha LLC.

## Upstream Anthropic Code

This repository is a fork of [anthropics/rattle](https://github.com/anthropics/rattle)
(Copyright 2026 Anthropic PBC). All unmodified upstream files remain governed by the
[Apache License 2.0](LICENSE) and their existing `NOTICE` files.

## Fork Additions and Modifications

Unless a file or folder says otherwise, all original files, formal proofs, compiler
frontend extensions (including `#![bounded]` and `cost { steps, mem_bytes, space }`),
experimental ARM64/x86-64/SIMD backends (tested, not verified), Nix build definitions, hardening gates, tests, and modifications authored in this fork by
Peter Marreck / Mecha LLC are licensed under the **GNU Affero General Public License,
version 3.0 only (`AGPL-3.0-only`)**.

The full text of the GNU Affero General Public License v3.0 is available at:
<https://www.gnu.org/licenses/agpl-3.0.txt>

In accordance with Section 7 and the Apache License 2.0 / GPLv3 compatibility terms:
- Upstream Apache-2.0 files retain their original copyright and license headers.
- Combined works distributing this fork's `AGPL-3.0-only` additions together with the
  Apache-2.0 upstream base are governed as a whole by `AGPL-3.0-only`.
- Any redistribution, fork, or network service incorporating this fork's additions must
  comply with `AGPL-3.0-only` (and therefore cannot be re-contributed under a permissive
  Apache-2.0-only inbound/outbound license without separate written permission).

In [the zlib experiments](lab/cost/original_zlib/README.md#licenses), the zlib lemmas,
patches, source generators and three adaptations of upstream MIR use Apache-2.0.
The general proof machinery and test driver retain the fork default.

## Work of Others

- [`wasm-model/`](wasm-model) is by the Open Rattle contributors, under the Apache License 2.0.
  It comes from [openrattleorg/rattle](https://github.com/openrattleorg/rattle).
- [`lab/codec/`](lab/codec) carries an MIT license.
- Upstream's third-party code keeps the notices in its folders.

## Commercial Licensing

For organizations, commercial products, or permissive-license integrations that cannot
comply with `AGPL-3.0-only`, commercial dual-licensing and verification consulting are
available directly from Peter Marreck / Mecha LLC (`peter@marreck.com`).
