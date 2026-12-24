# Fast RandomX miner (Monero, Zecnero)

Goal: mine Monero faster than stock XMRig on Cellhasher phones, with hashes identical to the official ones.

- Source: [xmrig-zecnero](https://gitlab.com/zecnero/xmrig-zecnero) at `4b7e89d` (XMRig 6.26 plus `rx/zecnero2`), the
  same code the Cellhasher Miner app ships. GPLv3: the changes are the files in `patches/`, published here next to the
  programs. No developer fee.
- `build.sh` builds `bin/xmrig-stock` (unchanged) and `bin/xmrig-fast` (patched) from the same source, so any speed
  difference comes from the patches alone. GitHub Actions rebuilds both on every push to a branch.
- `tests/hash_tests.sh` runs XMRig's benchmark for `rx/0`, `rx/2` and `rx/zecnero2` with every option and checks the
  result against XMRig's reference sums. It runs on GitHub's 64-bit ARM machines before anything is built for phones.
- `tests/phone_bench.sh` compares the two programs on one phone, taking turns, with cool-downs between runs.

## Patches

| Patch | What it does | Hashes | Speed on phones |
|---|---|---|---|
| 0001 dataset prefetch hint | `CH_RX_PREFETCH=0..6` picks the cache level of the dataset prefetch (upstream: 3, PLDL2STRM; 6 = none) | unchanged (a prefetch is only a hint) | not measured yet |
