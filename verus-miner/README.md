# Cellhasher Verus miner

A Verus (VRSC) CPU miner for 64-bit ARM phones. It mines VerusHash 2.3 and 2.2 and picks the version from each pool
job, so nothing has to be changed when the network upgrades.

## Tuned per core type

One program holds several versions of the hash code. Each mining thread looks at the CPU core it runs on and uses the
version that measured fastest there, so the big and small cores of one phone get different code. The choice is made in
`verus_sel_for_cpu()` in `verus/verusscan.cpp`, and each thread prints its choice when it starts.

With fewer threads than cores, the big cores are used first. A Galaxy Z Fold3 (Snapdragon 888) makes 7.0 MH/s with 8
threads and 5.1 MH/s with 4. `tests/phone_bench.sh` measures the versions on another phone.

## 1% fee

The miner has a 1% fee. For 60 seconds out of every 100 minutes it mines for Cellhasher, to
`RQJGcvqboXdDme3r2VKzaYViUnj6P8yQJz`, and then returns to your pool. The fee is printed when the miner starts and each
time it runs. The first fee minute comes at a random point in the first 100 minutes. If the fee pool can't be reached,
that fee minute is skipped. The code is in `fee.cpp`.

## Building

`build-android.sh NDK_FOLDER OUTPUT` makes `bin/ccminer`, the program that phones download. `build.sh` builds the miner on
an ARM64 Linux machine. `tests/` checks the hashes and the fee. On every change, GitHub Actions runs the tests, builds
`bin/ccminer` and commits it to the branch.

## Licence and credits

GPLv3, see `LICENSE.txt`. Based on [ccminer-ARM-percore](https://github.com/zzpajk/ccminer-ARM-percore) by zzpajk
(commit 4cb9680), which builds on the ARM miners by Oink70 and monkins1010 and on ccminer by tpruvot, Christian Buchner
and Christian H. Changes made here in December 2026: the 1% fee, the name and version, new build scripts, and the removal
of files that the ARM build does not use.
