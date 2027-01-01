# DE10-Lite FPGA Shield: Custom PCB with I²C Master

A custom Arduino-form-factor shield for the DE10-Lite (MAX 10 FPGA), designed in EasyEDA and assembled by JLCPCB, plus the SystemVerilog that brings up each block: a user LED, a TMP75 temperature sensor over I²C, two servo outputs and a MOSFET low-side switch with PWM. The PCB is based on Robert Feranec's "How to Make Custom Board: Arduino Shield in 2 Hours", redesigned to be 3.3 V-safe.

<!-- photo:start -->
![Shield plugged into the DE10-Lite](docs/img/shield-on-de10-lite.jpg)
<!-- photo:end -->

<!-- results:start -->
## Results

| Metric | Value | How measured |
|---|---|---|
| PCB design rule check | 0 errors | EasyEDA Design → Design Rule Check on the shield PCB |
| Blocks brought up | 4 (LED, TMP75, servo, MOSFET) | each top programmed on the board, checked against the pass column below |
| TMP75 over I²C | ACK at 0x48, reads 23.2 °C at room temperature | block 2 on hardware, HEX displays |
| Temperature accuracy | within ±1 °C of a reference thermometer | block 2 next to a reference thermometer, 5 min to settle, 5 readings 1 min apart from each, largest difference |
| I²C clock (SCL) | 100 kHz by design, 98 kHz measured | logic analyzer on SCL during a TMP75 read (block 2) |
| Servo pulse (hardware) | 1.00 ms (SW=0) to 2.00 ms (SW=255), 20 ms period | block 3, measured on SERVO 1, re-measured on the logic analyzer |
| MOSFET PWM (hardware) | 1000 Hz, ≈49.9 % duty at SW=128 | block 4, SW8 up, measured at the gate pin, re-measured on the logic analyzer (about 50 %) |
| I²C read path | PASS, temp_raw = 0x174 → "23.2C" | Icarus, `tb_b2_tmp75` with a behavioural TMP75 |
| Wrong-address detection | NACK flagged on LEDR0 | Icarus, `tb_b2_tmp75` with `SLAVE_ADDR=73` |
| Servo pulse | 1.0000 ms (SW=0) to 1.9996 ms (SW=255), 20.000 ms period | Icarus, `tb_b3_b4` (50,000 / 99,980 of 1,000,000 clocks) |
| MOSFET PWM | 1000.0 Hz, 49.9 % at SW=128, 256 duty steps | Icarus, `tb_b3_b4` |
<!-- results:end -->

## How it works

### PCB

Blocks: power LED, user LED, 2 servo headers, external power input with an EXT/5V power-select jumper (J8), a MOSFET output, and a TMP75 I²C temperature sensor.

- **3.3 V-safe I²C.** The TMP75 and its pull-ups sit on 3.3 V, so the FPGA pins never see 5 V.
- **Logic-level MOSFET.** IRLB8721 (Vth 1.7 V) fully switches from a 3.3 V GPIO.
- **Servos on their own 5 V.** Selected by the J8 jumper, so servo current doesn't load the board.
- Silkscreen: name, "Temporizo, ergo sum.", "UWATERLOO EE".

### FPGA

Four bring-up tops share one pin package (`rtl/shield_cfg_pkg.sv`), so the pin map lives in one place. Every top drives only its own pins and leaves the rest of the Arduino header high-Z.

| Block | Top | What it does | Pass when |
|---|---|---|---|
| 1 | `b1_led.sv` | SW0 drives the shield's user LED | LED follows SW0 |
| 2 | `b2_tmp75.sv` | reads the TMP75 every 250 ms, shows e.g. `23.2C` on HEX5..HEX0 | LEDR0 off, LEDR2 on, room temperature, rises when you touch the chip |
| 3 | `b3_servo.sv` | SW7..0 set the servo pulse 1.0 to 2.0 ms; SW9 = auto-sweep | servo follows the switches, sweeps end to end |
| 4 | `b4_mosfet.sv` | SW8 down: SW9 = load on/off. SW8 up: 1 kHz PWM, duty = SW7..0 | load switches; LED dims or fan slows with duty |

KEY0 is reset in blocks 2 to 4.

- **I²C master** (`i2c_master.sv`): byte-level, one command at a time (START, STOP, WRITE, READ). Each SCL period is 4 quarters of 125 clocks, so 100 kHz from 50 MHz. SDA changes while SCL is low and is sampled while SCL is high. Outputs are "pull low" signals; the top turns them into open-drain pins (`low ? 1'b0 : 1'bz`) and the shield's pull-ups make the 1s. SDA is synchronized with 2 flip-flops.
- **TMP75 controller** (`tmp75_ctrl.sv`): a 15-step script. Once: write 0x60 to the config register (12-bit, 0.0625 °C/LSB), then set the pointer to the temperature register. Loop: wait 250 ms, START, addr+R, read MSB (ACK), read LSB (NACK), STOP. The TMP75 keeps its pointer, so each read needs no repeated START. A write that isn't ACKed sets a sticky `nack_err`.
- **Display** (`b2_tmp75.sv`): `temp_raw = {msb, lsb[7:4]}`, sign-extended, then `(raw × 10) >>> 4` gives tenths of a degree. Dashes until the first reading, minus sign on HEX5, SW0 shows the raw MSB/LSB in hex.
- **Servo** (`servo_pwm.sv`, `b3_servo.sv`): a 20-bit counter wraps every 1,000,000 clocks (20 ms). Pulse = 50,000 + SW × 196 clocks. Auto-sweep moves 500 clocks per frame, about 2 s per direction.
- **MOSFET** (`b4_mosfet.sv`): 50,000-clock period (1 kHz), high while `cnt < SW × 195`. The maximum is 255 × 195 = 49,725 of 50,000, so 99.45 %, not 100 %.

## Specs

| Item | Value |
|---|---|
| Layers / thickness | 2 layers, 1.6 mm |
| Finish | black mask, HASL |
| Assembly | JLCPCB; 4 Arduino headers (J1–J4) hand-soldered |
| Sensor | TMP75 (I²C, address 0x48) |
| MOSFET | VBsemi IRLB8721PBF-VB |
| FPGA board | Terasic DE10-Lite, 10M50DAF484C7G, 50 MHz clock |

## Hardware

| Block | Parts | Arduino pin | `arduino_io` |
|---|---|---|---|
| Power LED | LED1 green 0805, R1 560 Ω, on +3V3 | always on | — |
| User LED | LED2 HL-PSC-2012U36FC, R5 560 Ω, on +3V3 | D8 (active low) | [8] |
| Temperature sensor | U1 TMP75AIDR, R2–R4 10 kΩ pull-ups to +3V3, C2 100 nF | top-row SDA/SCL (same net as A4/A5), ALERT on D2 | [14] SDA, [15] SCL |
| MOSFET output | Q1 IRLB8721PBF, R6 0 Ω gate, R7 10 kΩ pull-down, D1 S1A-13-F flyback, C4 100 nF, header J5 | D6 | [6] |
| Servo 1 / Servo 2 | J6 / J7 3-pin headers, C5 / C6 100 nF | D4 / D7 | [4] / [7] |
| External power | J9 2-pin input, C1 100 nF | +V_EXT | — |
| Power select | J8 3-pin jumper (+5V or +V_EXT → HDR_PWR), C3 100 µF | feeds servos + MOSFET load | — |
| Headers | J1 (8-pin power), J2 (6-pin analog), J3 (8-pin), J4 (10-pin) | Arduino Uno R3 layout | — |

On the DE10-Lite, A4/A5 go to the ADC, not to FPGA pins, so the I²C has to use the top-row SDA/SCL pins (`arduino_io[14]` / `[15]`).

Also needed for bring-up: male headers (2 × 8, 1 × 10, 1 × 6 pin), a jumper cap for J8, an SG90, a 5 V adapter and a small load for the MOSFET.

## Build and run

**PCB.** `hardware/` has the EasyEDA schematic and PCB source. Open them in EasyEDA Standard (File → Open → EasyEDA Source), then generate Gerbers, BOM and pick-and-place to order from JLCPCB.

**FPGA (Quartus Prime Lite).**
1. New project, device `10M50DAF484C7G`, add every file in `rtl/`.
2. Run the DE10-Lite base pin script (clock, switches, keys, LEDs, HEX), then `quartus/shield_pins.tcl` (Tools → Tcl Scripts) for the Arduino header.
3. Right-click a block's top file → Set as Top-Level Entity, compile, program over USB-Blaster.

**Simulation (Icarus Verilog).** From the repo root:

```
sim/run_sims.sh
```

or one at a time:

```
iverilog -g2012 -o tb.vvp rtl/shield_cfg_pkg.sv rtl/hex7seg.sv rtl/i2c_master.sv rtl/tmp75_ctrl.sv rtl/b2_tmp75.sv sim/tb_b2_tmp75.sv && vvp tb.vvp
iverilog -g2012 -o tb2.vvp rtl/shield_cfg_pkg.sv rtl/servo_pwm.sv rtl/b3_servo.sv rtl/b4_mosfet.sv sim/tb_b3_b4.sv && vvp tb2.vvp
iverilog -g2012 -Ptb_b2_tmp75.SLAVE_ADDR=73 -o tbn.vvp rtl/shield_cfg_pkg.sv rtl/hex7seg.sv rtl/i2c_master.sv rtl/tmp75_ctrl.sv rtl/b2_tmp75.sv sim/tb_b2_tmp75.sv && vvp tbn.vvp
```

## Verification

`tb_b2_tmp75` runs block 2 against a behavioural TMP75 on a pulled-up bus (`tri1`). It checks the config byte, the 12-bit reading, the HEX digits and the decimal point. With `SLAVE_ADDR=73` nothing ACKs, and the test checks that LEDR0 flags it. `tb_b3_b4` measures pulse widths and periods in clock cycles.

```
starts=4 stops=4 reads=2 ptr=00 cfg=60
temp_raw=174 valid=1 nack_err=0
HEX: 2 3. 2 c
RAW: 17 40
PASS

servo SW=0   : high=50000 cycles (1.0000 ms) period=1000000 (20.000 ms)
servo SW=255 : high=99980 cycles (1.9996 ms) period=1000000
mosfet PWM 128: high=24960 of 50000 cycles (49.9%), 1000.0 Hz
```

Hardware bring-up order:
1. 3.3 V and 5 V not shorted to GND
2. user LED (block 1)
3. read the TMP75 over I²C (block 2)
4. sweep a servo (block 3)
5. switch a load through the MOSFET (block 4)

<!-- notes:start -->
### Bring-up notes

| Symptom | Cause | Fix | Confirmed by |
|---|---|---|---|
| A4/A5 on the DE10-Lite go to the ADC, not to FPGA pins, so Uno-style I²C on A4/A5 would not work (caught while mapping pins, before it failed) | DE10-Lite header wiring | I²C on the top-row SDA/SCL, `arduino_io[14]` / `[15]` | TMP75 ACKed at 0x48 and read 23.2 °C |
| Grey, grainy joints on MOSFET Q1; solder melted slowly | not enough heat, old solder on the pad | cleared with solder wick, re-flowed with flux and a hotter tip | continuity check; 49.9 % duty at 1 kHz on the gate |
<!-- notes:end -->

## Photos and captures

### PCB render

![PCB render, top](docs/img/pcb-top.png)

### Schematic

![Schematic](docs/img/schematic.png)

<!-- temperature on the HEX displays, servo at one end of its sweep, I2C read capture go here -->

## Credits

PCB based on Robert Feranec's Arduino shield course.

## Repo layout

```
hardware/  EasyEDA schematic + PCB source
rtl/       SystemVerilog: pin package, 4 block tops, I2C master, TMP75 controller, servo PWM, 7-seg
sim/       Icarus testbenches + run_sims.sh
quartus/   Arduino header pin assignments
docs/img/  photo, PCB render, schematic
```
