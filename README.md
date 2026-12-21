# SKY130 CMOS Inverter and 5-Stage Ring Oscillator

A minimum-length CMOS inverter and a 5-stage ring oscillator, designed from my own device measurements in the open-source SkyWater SKY130 PDK, then laid out, verified and characterised across process, temperature and Monte Carlo variation. Everything was done with open-source tools.

| Result | Value |
|---|---|
| Inverter switching point VM | 0.895 V simulated, 0.901 V hand-predicted (0.7% apart) |
| Inverter FO4 delay | 56.9 ps pre-layout, 59.4 ps post-layout (+4.3%) |
| Ring oscillator frequency | 3.16 GHz pre-layout, 2.51 GHz post-layout |
| Ring supply sensitivity (KVDD) | 2.65 GHz/V |
| Monte Carlo, 100 runs | VM sigma = 11.4 mV, FO4 delay sigma = 1.8%, ring frequency sigma = 2.3% |
| Layout | DRC clean, LVS "Circuits match uniquely" (inverter and ring) |

Full write-up with every derivation, plot and table: [datasheet.pdf](datasheet.pdf)

## Design flow

1. Measure the SKY130 devices (Vt, uCox, lambda) for NMOS and PMOS
2. Size the inverter by hand from those numbers and predict VM
3. Simulate VTC, noise margins, gain, FO4 delay and power
4. Lay out in Magic, then DRC, LVS and parasitic extraction
5. Re-simulate post-layout and explain every hand-vs-sim gap
6. Build a 5-stage ring oscillator from the same cell (schematic and layout)
7. Run 5 corners x 3 temperatures and 100 Monte Carlo runs

**Conditions:** SKY130 (sky130A), nfet_01v8 / pfet_01v8, L = 0.15 um, VDD = 1.8 V, TT, 27 C unless stated.
**Tools:** xschem, ngspice-42, Magic 8.3, Netgen, KLayout, on Ubuntu 24.04 (WSL).

## 1. Device characterisation

Measured at |Vds| = 0.9 V, the bias each transistor sees at the inverter switching point.

| Parameter | NMOS | PMOS |
|---|---|---|
| Vt | 0.594 V | 0.572 V |
| uCox (effective) | 113.6 uA/V^2 | 32.1 uA/V^2 |
| lambda | 0.289 1/V | 0.678 1/V |

Effective un/up = 3.54, well above the textbook 2 to 2.5, which is why I measured instead of assuming.

<img src="01_nmos_sqrtId_vs_Vgs.png" width="420"> <img src="02_nmos_Id_vs_Vds.png" width="420">

## 2. Inverter design and simulation

Sizing for VM = VDD/2: Wp/Wn = (un/up) x [(VDD/2 - Vtn)/(VDD/2 - |Vtp|)]^2 = 3.08, so Wn = 1 um, Wp = 3.1 um.

| Quantity | Hand | Simulation |
|---|---|---|
| VM | 0.901 V | 0.895 V |
| NML / NMH | 0.821 / 0.821 V | 0.767 / 0.779 V |
| Peak gain | -13.1 | -11.2 |
| FO4 delay | ~50-60 ps | 56.9 ps |
| Energy per cycle (FO4) | ~89 fJ | 77.8 fJ |

<img src="04_inverter_schematic.png" width="300"> <img src="05_inverter_vtc.png" width="540">

<img src="06_inverter_fo4.png" width="840">

## 3. Inverter layout and post-layout

PMOS on top in its n-well, NMOS below, metal1 for gate and output, li1 for source-to-tap links. DRC clean, LVS clean.

| Quantity | Pre-layout | Post-layout |
|---|---|---|
| FO4 delay | 56.9 ps | 59.4 ps (+4.3%) |
| Energy per cycle | 77.8 fJ | 83.3 fJ (+7.1%) |
| VM, noise margins | unchanged (C-only extraction does not affect DC) | |

<img src="07_inverter_layout.png" width="220"> <img src="09_inverter_postlayout.png" width="620">

## 4. 5-stage ring oscillator

Five inverter cells in a loop plus an output buffer.

| Quantity | Hand (step input) | Hand (slope-aware) | Simulation |
|---|---|---|---|
| Frequency | 4-5 GHz | 2.75 GHz | 3.16 GHz |
| Delay per stage | 20-25 ps | 36 ps | 31.7 ps |
| Duty cycle | 50% | | 51.2% |

The step-input model was 30% optimistic: in a ring every input edge is as slow as every output edge. Adding the input slope, tp = sqrt(tp_step^2 + (t_in/2)^2), brings the estimate within 13%.

Layout: six instances of the inverter cell, metal1 between neighbours, metal2 feedback from stage 5 to stage 1. DRC clean, LVS "Circuits match uniquely".

<img src="12_ring_layout.png" width="840">

**Post-layout:** 3.16 GHz to 2.51 GHz (-20.6%), which misses my 20% budget by 0.6 points. Energy per cycle shows each node gained about 3.6 fF, mostly from inside the inverter cell. Planned fix: a two-finger PMOS with a shared drain, no unused gate contacts and a shorter output route.

## 5. Corners, temperature and Monte Carlo

<img src="14_pvt.png" width="840">

<img src="15_monte_carlo.png" width="840">

| Spec | Nominal | Monte Carlo (100) | PVT (15) |
|---|---|---|---|
| VM 0.9 V +/- 5% | 0.895 V | 100/100 | 6/15 |
| Noise margins >= 0.6 V | 0.767 V | 100/100 | 15/15 |
| tpLH vs tpHL within 10% | 4.4% | 92/100 | 7/15 |
| Ring duty 50% +/- 5% | 51.2% | 100/100 | 15/15 |

## What I learned

- Measure the process at the bias you design for; textbook values would have put VM well off target.
- DRC cannot see shorts. Net highlighting and LVS can.
- A hand model is only as good as its assumptions: the ring's step-input estimate missed by 30% until the input slope was included.
- Energy per cycle (C = E / VDD^2) is a quick way to find the real load capacitance from a simulation.

More in [learning_notes.md](learning_notes.md).

## Repository contents

| File | Contents |
|---|---|
| `datasheet.pdf` | Full datasheet with all derivations, plots and tables |
| `learning_notes.md` | Learning notes |
| `01_...png` to `15_...png` | Plots, schematics and layout screenshots |
| `corners.sh`, `mc.sh` | ngspice scripts: 5 corners x 3 temperatures, and Monte Carlo |
| `corners_results.csv`, `mc_results.csv` | Corner and Monte Carlo results |
| `ring_osc_lvs_output.txt` | Ring oscillator LVS report |

Schematics (xschem), layouts (Magic `.mag`, GDS) and netlists will be added later.

## Author

Gokul S. Nair, M.Tech VLSI Design, Amrita Vishwa Vidyapeetham, Coimbatore
