#!/bin/bash
# Process corners x temperature for the inverter (VTC, FO4/power) and the ring oscillator.
# Run from the project folder:  bash corners.sh
SIM=${SIM:-$HOME/.xschem/simulations}
OUT=corners_results.csv
mkdir -p corner_runs
echo "circuit,corner,temp_C,quantity,value" > "$OUT"

run() {  # $1 = name, $2 = netlist, $3 = corner, $4 = temperature
  local f="corner_runs/${1}_${3}_${4}.spice"
  sed -e "/^\.lib .*sky130\.lib\.spice/s/ [a-z][a-z]\$/ $3/" \
      -e "/^\.lib .*sky130\.lib\.spice/a .temp $4" \
      -e '/^foreach/,/^end/d' "$2" > "$f"
  ngspice -b "$f" > "${f%.spice}.log" 2>&1
  grep -E '^(vm|nml|nmh|gmax|tphl|tplh|tp|pdut|edut|freq|tp_stage|duty|pwr|epc) = ' "${f%.spice}.log" |
    while read -r q eq v; do echo "$1,$3,$4,$q,$v" >> "$OUT"; done
}

for nl in inverter_tb.spice inverter_power_tb.spice ring_osc_tb.spice; do
  [ -f "$SIM/$nl" ] || { echo "Missing $SIM/$nl - open it in xschem and click Netlist first"; exit 1; }
done

for c in tt ss ff sf fs; do
  for t in -40 27 125; do
    run inverter_vtc "$SIM/inverter_tb.spice"       "$c" "$t"
    run inverter_fo4 "$SIM/inverter_power_tb.spice" "$c" "$t"
    run ring_osc     "$SIM/ring_osc_tb.spice"       "$c" "$t"
    echo "done: corner $c, $t C"
  done
done
echo "All done. Results in $OUT ($(($(wc -l < "$OUT") - 1)) values)"
