#!/bin/bash
# Storage-limit measurement: variants on the same maps. Usage: [ARMS="off open ..."] run.sh <sim binary> <out dir> [turns]
SIM="$1"; OUT="$2"; TURNS="${3:-500}"
mkdir -p "$OUT"
flags() {
  case "$1" in
    off)   echo "--store off" ;;
    open)  echo "--store on" ;;
    cap)   echo "--store on --maxstores 3 --maxlevel 5" ;;
    tight) echo "--store on --maxstores 3 --maxlevel 5 --steps 300,600,1500,10000,12000,250000" ;;
    brake25) echo "--store on --brake 0.25 --steps 300,600,1500,10000,12000,250000" ;;
    brake50) echo "--store on --brake 0.5 --steps 300,600,1500,10000,12000,250000" ;;
  esac
}
export -f flags
export SIM OUT TURNS
for seed in 40001 40002 40003 40004 40005 40006 40007 40008; do
  for mode in off on; do
    for arm in ${ARMS:-off open cap tight}; do echo "$arm $seed $mode"; done
  done
done | xargs -P 4 -n 3 bash -c 'timeout 2400 "$SIM" --games 1 --seed "$1" --modes "$2" --players 4 --turns "$TURNS" $(flags "$0") > "$OUT/$0-$1-$2.json" 2> "$OUT/$0-$1-$2.err" || echo "failed $0 $1 $2" >> "$OUT/failed.txt"'
echo done > "$OUT/finished"
