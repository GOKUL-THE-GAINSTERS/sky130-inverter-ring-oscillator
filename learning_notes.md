# Learning Notes: SKY130 Inverter and Ring Oscillator

Notes written while doing the project, in plain words, for anyone studying the same topics.

## 1. Device characterisation

- **Why measure before designing:** textbook values (un/up ~ 2-2.5, Vt ~ 0.45 V) do not match a real short-channel process. In SKY130 at L = 0.15 um, the measured effective un/up was 3.54, not 2-2.5.
- **Two-point sqrt(Id) method:** in saturation, sqrt(Id) = sqrt(uCox W/2L) (Vgs - Vt) is a straight line. Slope gives uCox, x-intercept gives Vt.
- **Which points to pick:** a little above Vt (about Vt + 0.1 to Vt + 0.4 V). Near Vt the device is in weak inversion; at high Vgs, velocity saturation and mobility reduction bend the curve. Results depend slightly on the chosen points, so always state them.
- **Channel-length modulation (lambda):** higher Vds moves the pinch-off point toward the source, so the channel gets shorter and Id rises. Model: Id = (1/2) uCox (W/L)(Vgs - Vt)^2 (1 + lambda Vds). lambda is proportional to 1/L, so it is large at minimum L.
- **Effect of lambda on extraction:** at fixed Vds, (1 + lambda Vds) is a constant. It inflates the extracted uCox but does not change Vt.
- **Measure at the condition you design for:** at the inverter switching point, each transistor has |Vds| = VDD/2 = 0.9 V. Measuring uCox at |Vds| = 0.9 V gives the real currents at that point.
- **lambda from two points:** lambda = (I2 - I1)/(I1 V2 - I2 V1). Early voltage VA = 1/lambda (the Id-Vds line extended back crosses the axis at -VA).
- **PMOS lambda was more than 2x NMOS lambda** at L = 0.15 um, so the (1 + lambda Vds) factors do not cancel fully in the un/up ratio.
- **PMOS test bench:** only voltage differences (Vsg, Vsd) matter to a transistor. Source at VDD (textbook style) and source at ground with negative voltages give the same result.

## 2. Inverter VTC

- **VM (switching threshold):** the input voltage where Vout = Vin. From Idn = Idp with both in saturation: VM = [Vtn + r (VDD - |Vtp|)]/(1 + r), r = sqrt(kp/kn).
- **Sizing for VM = VDD/2:** Wp/Wn = (un/up) [(VDD/2 - Vtn)/(VDD/2 - |Vtp|)]^2. Result here: 3.08, chosen Wp = 3.1 um.
- **Hand vs sim:** predicted VM = 0.901 V, simulated 0.895 V (0.7% off).
- **Noise margins:** VIL and VIH are where the VTC slope = -1. NML = VIL - VOL, NMH = VOH - VIH. Simulated NML = 0.767 V, NMH = 0.779 V.
- **Why simulated NM < textbook formula:** the symmetric formula (3VDD + 2Vt)/8 assumes lambda = 0, i.e. infinite gain. The real peak gain is only about 11, so the transition is less steep.
- **Peak gain hand check:** Av = -(gmn + gmp)/(gdsn + gdsp) = -(2/Vovn + 2/Vovp)/(lambda_n + lambda_p) = -13.1. Simulated: -11.2.

## 3. Inverter FO4 delay

- **FO4 delay:** delay of an inverter driving 4 copies of itself. It is the standard way to compare the speed of different processes.
- **Hand model:** tp = 0.69 Req CL, Req = 3 VDD/(4 Idsat). Rough hand estimate 50-60 ps, simulated 56.9 ps.
- **tpLH vs tpHL:** hand predicted tpLH < tpHL because Rp (2.61 kOhm) < Rn (2.99 kOhm). Simulation agreed (55.7 ps vs 58.1 ps).
- **Spikes at each edge (Miller feedthrough):** the small overshoot above VDD and undershoot below 0 V come from the gate-drain capacitance Cgd. The input edge couples straight to the output before the transistors have time to switch.
- **Honest limitation:** the shaping inverter drives only one gate, so the DUT input edge is sharper than in a real FO4 chain. The reported tp is slightly optimistic. Fix: give the shaping inverter its own FO4 load.

## 4. Tool lessons (xschem + ngspice)

- **"undriven node" on an output pin is a real error:** it means the pin is not touching the net. Check the netlist (drains showed up on net1 instead of out).
- **Labels must touch pins square-on-square;** use K (highlight net) to confirm a connection.
- **Copying the PDK xschemrc breaks symbol paths,** because it adds "its own folder" to the library path. Source it from its real location instead.
- **xschem runs ngspice in ~/.xschem/simulations,** so .spiceinit must be there or in the home folder.
- **Interactive dc commands after a run can fail to find sources;** put all sweeps inside the .control block instead.

## 5. Inverter power

- **Measure one block's power with its own supply:** give the device under test a separate source so its current is not mixed with the driver and load currents.
- **Dynamic energy:** each cycle the supply delivers CL VDD^2. Half is stored on CL, half is lost as heat in the PMOS; the stored half is then dumped through the NMOS. So E per cycle = CL VDD^2 and P = CL VDD^2 f.
- **Result:** 77.8 fJ per cycle, 38.9 uW at 500 MHz. Working backwards, C_eff = E/VDD^2 = 24 fF. This is a neat trick to find the real load capacitance from a simulation.
- **Hand vs sim lesson:** I expected sim > hand because short-circuit current adds energy. It came out lower because my assumed CL (27.5 fF) was too high, and the sharp input edge kept short-circuit current small. Assumptions should be written down so they can be checked.
- **Leakage:** 531 pA when the output is low (PMOS off) vs 6.7 pA when high (NMOS off). The PMOS is 3.1x wider and has a slightly lower |Vt|, and subthreshold leakage grows exponentially as Vt drops. Leakage power (~0.5 nW) is about 100,000x smaller than dynamic power here.
- **Magic must be new enough for the PDK:** the SKY130 tech file asked for Magic 8.3.693, but 8.3.676 was installed. Magic silently fell back to the "minimum" demo technology. Always check the console for `Using technology "sky130A"`. Fix: update Magic from source (git pull, configure, make, make install); now 8.3.715.

## 6. Inverter layout (Magic)

- **li1 (local interconnect):** SKY130 has a thin titanium-nitride layer between the device contacts and metal1. Contacts land on li1 first (licon), then mcon goes up to metal1. Higher resistance than metal1, so use it only for very short connections (here: source to tap ring).
- **Magic has no live link to the schematic.** The netlist file is the link: Import SPICE uses it to create the devices, and LVS compares the layout against it.
- **Import SPICE also drops pin boxes on top of the devices.** Remove them before routing; one sat on a gate contact and would have shorted vss to the gate.
- **The box is the ruler:** left-click and right-click set the corners, `box` prints width x height in um.
- **"s" pressed three times selects the whole electrical net** (like highlighting a net in Virtuoso). Use it to check that out joins both drains and that sources join their rings without touching the drains.
- **DRC rules met and how they were fixed:**
  - met1.6 (metal1 minimum area 0.083 um^2): unused gate-contact squares are too small; enlarge them with a metal1 patch.
  - met1.2 (metal1 spacing 0.14 um): two pieces of the same net 0.09 um apart; DRC does not know they are the same net, so fill the gap.
  - "This layer can't abut or partially overlap between subcells": an extra mcon drawn on a strip that already had the generator's contacts. Remove it; the tab only needs to touch the existing metal1.
- **"Cell inverter has N error tiles" vs "Total DRC errors found: 0":** the first line is the top cell; the second counts subcells. Clean means no line for the top cell.
- **Labels must sit on top-cell paint;** a label placed in empty space becomes a floating outline. Label text size is only cosmetic.
- **LVS result:** netgen reported "Circuits match uniquely".

## 7. PEX and post-layout simulation

- **Check the extracted port order.** Magic wrote `.subckt inverter in out vdd vss`; the schematic had `vdd in out vss`. Connecting by position without checking would swap vdd and in.
- **Rename the extracted cell** (inverter_pex) so it does not clash with the schematic's subcircuit of the same name.
- **Biggest single parasitic: n-well to substrate (1.76 fF).** It sits on vdd, so it does not slow the signal, but it is part of the supply capacitance.
- **Post-layout result:** FO4 delay +4.3% (56.9 to 59.4 ps), energy +7.1%. Energy follows the total switched capacitance; delay rises less because most of the load is the 4 fan-out gates, which the layout does not change.
- **Negative extracted caps** can appear from coupling-cap subtraction; tiny ones are harmless.
- **Save the generated device cells too:** the layout only points to the generator's device cells (sky130_fd_pr__pfet_01v8_2GA6M7, sky130_fd_pr__nfet_01v8_34VMYE). When Magic asks "write, autowrite, flush, skip, or abort", choose autowrite. A complete layout = inverter.mag + both device .mag files, kept together.

## 8. Ring oscillator

- **Why N must be odd:** an even ring has a stable state (0101...) and latches. An odd ring has no consistent state, so it keeps flipping.
- **Output buffer:** measure through an extra inverter outside the loop so the probe does not load the ring. The feedback must come from the last ring stage (x5), never from the buffer.
- **Start-up:** .ic v(n1)=0 stops ngspice from sitting at the balanced point.
- **Step-input hand models underestimate ring delay:** in a ring every input edge is as slow as every output edge. tp = sqrt(tp_step^2 + (t_in/2)^2) gave 36 ps against 31.7 ps simulated; the step model gave 20-25 ps.
- **Find the load from energy:** E = N C VDD^2 gave C = 10 fF per node, consistent with 1 gate + own drain.
- **Wider transistors barely speed up a ring:** each stage drives a copy of itself, so the load grows with the drive.
- **ngspice trap:** in the control language `>` means "write to a file". Use `gt` for greater-than.
- **KVDD:** 2.65 GHz/V. The ring is a supply-controlled oscillator, the basis of a ring VCO.

## 9. Ring oscillator layout

- **Hierarchical layout:** place the finished inverter cell 6 times (getcell, then copy e by the pitch). Select a whole cell by name (`select cell inverter_0`) when it is expanded.
- **Separate n-wells need >= 1.27 um spacing** (SKY130), so cells were spaced 1.5 um apart.
- **DRC cannot see shorts.** A continuous metal1 bar touching every gate and output would pass DRC. Check nets with s s s and finish with LVS.
- **Crossing wires go up a layer:** the feedback runs in metal2 over the metal1 signals and connects only through via1.
- **Exact boxes by command:** `box size 0.26um 0.26um` for via1, then `box grow n/s/e/w 0.1um` for the pads. Via1 in Magic's SKY130 style must be drawn >= 0.26 um.
- **Supply rails on the outer edge of the rings** so they cannot touch the gate contacts just inside.
- **LVS against a hand-written reference netlist** of 6 inverter instances: matched uniquely. Pin-name "Mismatch" lines for the inner inverter cell are netgen renaming pins before matching; the final result is what counts.
- **Find where the parasitic cap lives before fixing layout.** The ring lost 20.6% after layout, but the inverter cell alone already added ~1.7 fF per output. Cell-internal parasitics (drain area, contact pads, the output route) are likely the main part, so a better cell helps more than shorter wires between cells.
- **Interleaved placement (1-5-2-4-3):** no wire longer than 2 cells and equal stage loads; useful for evenly spaced multi-phase outputs, but not a cure for cell-internal capacitance.
