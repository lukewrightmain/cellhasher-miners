#!/system/bin/sh
# Compares xmrig-stock and xmrig-fast on one phone. Put it next to both programs in /data/local/tmp/fastrx and run
#   nohup sh phone_bench.sh CPU_MASK THREADS [ROUNDS] > bench.log 2>&1 &
# CPU_MASK: hex mask of the cores to use (0xf0 = cpu4-7, the big cores on a Snapdragon 888), THREADS: how many.
# Every run is XMRig's fixed 250K-hash benchmark (rx/0, fast mode), so each program does exactly the same work and
# the printed sum must be 7D6054757BB08A63. Programs take turns in each round and the phone cools to the starting
# temperature before every run. The last part runs each program once for 1M hashes (about 20 minutes) so heat
# throttling is included. Battery current is only meaningful when the phone is not charging.
cd "$(dirname "$0")" || exit 1
chmod 755 xmrig-stock xmrig-fast
rounds=${3:-3}
heat() { t=$(dumpsys thermalservice | grep -m 1 'mName=AP,' | sed 's/.*mValue=//;s/\..*//'); echo "${t:-0}"; }
base=$(heat); [ "$base" -lt 36 ] && base=36
cool() { n=0; while [ "$(heat)" -gt $((base + 2)) ] && [ $n -lt 40 ]; do sleep 15; n=$((n + 1)); done; }
ps=/sys/class/power_supply/battery

run() { # run NAME SIZE ENV... PROGRAM
	name=$1; size=$2; shift 2; cool; t0=$(heat); rm -f run.log
	"$@" --bench="$size" -a rx/0 -t "$THREADS" --cpu-affinity="$MASK" --no-color --log-file=run.log > /dev/null 2>&1 & pid=$!
	ua=0; n=0
	while ! grep -q 'hash sum' run.log && kill -0 $pid 2>/dev/null; do
		sleep 5; c=$(cat $ps/current_now 2>/dev/null || echo 0); ua=$((ua + ${c#-})); n=$((n + 1))
	done
	kill $pid 2>/dev/null; wait $pid 2>/dev/null
	r=$(grep -o 'finished in.*' run.log | sed 's/finished in //;s/hash sum = //')
	echo "$name | $size | $r | heat $t0 -> $(heat) | battery $((ua / (n > 0 ? n : 1) / 1000)) mA, $(cat $ps/status 2>/dev/null)"
	hs=$(echo "$r" | sed -n 's/.*(\([0-9.]*\) h\/s).*/\1/p'); sum=${r##* }
	ok=BAD; { [ "$sum" = 7D6054757BB08A63 ] || [ "$sum" = 898B6E0431C28A6B ]; } && ok=ok
	echo "$name $size ${hs:-none} H/s hash-$ok ${t0}-$(heat)C" >> summary.txt
}
trap 'kill $pid 2>/dev/null; pkill -f xmrig-stock; pkill -f xmrig-fast' EXIT INT TERM
rm -f summary.txt

MASK=$1; THREADS=$2
echo "== $(getprop ro.product.model) $(getprop ro.serialno) $(getprop ro.board.platform), Android $(getprop ro.build.version.release)"
grep 'CPU part' /proc/cpuinfo | tr -s '\n\t ' ' '; echo
echo "transparent huge pages: $(cat /sys/kernel/mm/transparent_hugepage/enabled 2>/dev/null || echo 'not available')"
echo "mask $MASK, $THREADS threads, starting heat $(heat)"
i=1
while [ $i -le "$rounds" ]; do
	echo "== round $i"
	run stock 250K ./xmrig-stock
	run fast-p3 250K env CH_RX_PREFETCH=3 ./xmrig-fast
	for p in 0 1 2 4 6; do run "fast-p$p" 250K env CH_RX_PREFETCH=$p ./xmrig-fast; done
	i=$((i + 1))
done
echo "== long runs (heat throttling included)"
run stock 1M ./xmrig-stock
run fast-best 1M env CH_RX_PREFETCH="${BEST:-3}" ./xmrig-fast
echo "== summary (program, hashes, speed, hash check, heat before-after)"
cat summary.txt
echo FINISHED
