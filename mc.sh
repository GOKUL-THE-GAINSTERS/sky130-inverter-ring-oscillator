#!/bin/bash
# Monte Carlo (process + mismatch, ".lib ... mc") for the inverter and ring oscillator.
# Each run gets its own random seed through a per-run .spiceinit.
# Run from the project folder:  N=100 bash mc.sh
SIM=${SIM:-$HOME/.xschem/simulations}
N=${N:-100}
OUT=mc_results.csv
mkdir -p mc_runs
echo "circuit,run,quantity,value" > "$OUT"
prep() {  # $1 = name, $2 = netlist
  sed -e "/^\.lib .*sky130\.lib\.spice/s/ [a-z][a-z]\$/ mc/" \
      -e '/^foreach/,/^end/d' "$2" > "mc_runs/$1.spice"
}
prep inverter_vtc "$SIM/inverter_tb.spice"
prep inverter_fo4 "$SIM/inverter_power_tb.spice"
prep ring_osc     "$SIM/ring_osc_tb.spice"
for i in $(seq 1 "$N"); do
  d="mc_runs/r$i"; mkdir -p "$d"
  { cat "$PDK_ROOT/sky130A/libs.tech/ngspice/spinit"; echo "set rndseed=$i"; } > "$d/.spiceinit"
  for n in inverter_vtc inverter_fo4 ring_osc; do
    (cd "$d" && ngspice -b "../$n.spice" > "$n.log" 2>&1)
    grep -E '^(vm|nml|nmh|gmax|tphl|tplh|tp|pdut|freq|tp_stage|duty|pwr) = ' "$d/$n.log" |
      while read -r q eq v; do echo "$n,$i,$q,$v" >> "$OUT"; done
  done
  echo "run $i of $N done"
done
echo "All done. Results in $OUT"
