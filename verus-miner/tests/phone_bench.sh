#!/system/bin/sh
# Speed test on a phone, about 30 minutes. Put it next to ccminer in /data/local/tmp/verus and start it with
#   nohup sh phone_bench.sh BIG MIDDLE SMALL WALLET.NAME > bench.log 2>&1 &
# BIG MIDDLE SMALL: one CPU number of each core type (7 4 0 on a Snapdragon 888).
# It times every VerusHash 2.3 variant twice on each core type, then all cores at two priorities, then mines 5 minutes to WALLET.
cd "$(dirname "$0")" || exit 1
# whole degrees next to the processor (Samsung's "AP" sensor), 0 on phones without it; the battery sensor reads -20 without a battery
heat() { t=$(dumpsys thermalservice | grep -m 1 'mName=AP,' | sed 's/.*mValue=//;s/\..*//'); echo "${t:-0}"; }
cool() { n=0; while [ "$(heat)" -gt 40 ] && [ $n -lt 20 ]; do sleep 15; n=$((n + 1)); done; }
t() {
	cpu=$1; shift; cool
	r=$(env VERUS_V23=1 VERUS_PIN="$cpu" "$@" ./ccminer -a verus --benchmark -t 1 --no-color --time-limit=12 2>&1)
	echo "cpu$cpu $* | $(echo "$r" | grep Benchmark: | tail -1 | cut -c23-) | $(echo "$r" | grep -E '2\.3' | tail -1 | cut -c23-) | $(heat)"
	sleep 3
}
big() {
	t "$1" VERUS_SEL=483; t "$1" VERUS_SEL=7552; t "$1" VERUS_SEL=1644174720
	t "$1" VERUS_SEL=2467 VERUS_X3=1; t "$1" VERUS_SEL=419 VERUS_X3=1
	t "$1" VERUS_SEL=2467 VERUS_X4=1; t "$1" VERUS_SEL=419 VERUS_X4=1; t "$1" VERUS_SEL=2467 VERUS_X5=0xff
}
small() { t "$1" VERUS_SEL1=396416; t "$1" VERUS_SEL1=263296; t "$1" VERUS_SEL1=128; t "$1" VERUS_SEL1=0; }

grep 'CPU part' /proc/cpuinfo | tr -s '\n\t ' ' '; echo
cat /sys/devices/system/cpu/cpu*/cpufreq/cpuinfo_max_freq | tr '\n' ' '; echo
big "$1"; big "$2"; small "$3"; big "$1"; big "$2"; small "$3"
for prio in 0 1; do
	cool; echo "== all cores, 90 s, --cpu-priority $prio"
	VERUS_V23=1 ./ccminer -a verus --benchmark -t "$(nproc)" --no-color --cpu-priority $prio --time-limit=90 2>&1 | grep -E 'thread|Benchmark|bound'
done
cool; echo "== real pool, 5 min"
timeout 300 ./ccminer -a verus -t "$(nproc)" -o stratum+tcp://na.luckpool.net:3960 -u "$4" -p x --no-color 2>&1 | grep -v 'CPU T'
echo "temperature $(heat)"
echo FINISHED
