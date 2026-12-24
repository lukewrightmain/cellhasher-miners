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
| 0001 dataset prefetch hint | Prefetches the next dataset line with PLDL1STRM instead of upstream's PLDL2STRM. `CH_RX_PREFETCH=0..6` picks another (3 = upstream, 6 = none) | unchanged (a prefetch is only a hint) | +3.6% inside the miner app, +1.7% from adb shell (Galaxy Z Fold3) |

## Measured

Inside the Cellhasher Miner app with the app on screen, same Fold3, cores 4-7, 250K, programs taking turns:
stock 842.1 / 868.0 H/s, fast 887.4 / 883.7 H/s (+3.6% on average). All hash sums correct.

Where the miner runs matters far more than the code. Same phone, stock XMRig: app on screen about 900 H/s, home screen
showing about 685, screen off about 180-200 (Android moves the app to its background group, cores 0-2 only).
Started from `adb shell` it does about 680 whether the screen is on or off.

From `adb shell`:

Galaxy Z Fold3 R3CRB0726FZ (Snapdragon 888), cores 4-7, 4 threads, 250K benchmark started from `adb shell`, two rounds,
programs taking turns, phone cooled to 37-38 C before each run (ended at 52-55 C). All hash sums correct.

| Program | Round 1 | Round 2 |
|---|---|---|
| stock | 681.6 | 682.8 |
| prefetch 0 PLDL1KEEP | 665.4 | 667.1 |
| **prefetch 1 PLDL1STRM (new default)** | **692.8** | **694.8** |
| prefetch 2 PLDL2KEEP | 685.5 | 683.7 |
| prefetch 3 PLDL2STRM (same as stock) | 671.2 | 683.9 |
| prefetch 4 PLDL3KEEP | 651.1 | 649.1 |

Stock over 1M hashes (heat included): 689.9 H/s. Without any prefetch the speed halves (ARM server test), so memory
latency is what limits these phones; changes to the hashing code itself can only win a few percent.
