# de10-lite-shield

An Arduino-form-factor shield for the DE10-Lite's 3.3 V Arduino header, designed in EasyEDA and assembled by JLCPCB. Based on Robert Feranec's "How to Make Custom Board: Arduino Shield in 2 Hours", redesigned to be 3.3 V-safe.

<!-- photo:start -->
![Shield plugged into the DE10-Lite](docs/img/shield-on-de10-lite.jpg)
<!-- photo:end -->

<!-- results:start -->
<!-- results:end -->

## How it works

Blocks: power LED, user LED, 2 servo headers, external power input with an EXT/5V power-select jumper (J8), a MOSFET output, and a TMP75 I²C temperature sensor.

- **3.3 V-safe I²C.** The TMP75 and its pull-ups sit on 3.3 V, so the FPGA pins never see 5 V.
- **Logic-level MOSFET.** IRLB8721 (Vth 1.7 V) fully switches from a 3.3 V GPIO.
- **Servos on their own 5 V.** Selected by the J8 jumper, so servo current doesn't load the board.
- Silkscreen: name, "Temporizo, ergo sum.", "UWATERLOO EE".

## Specs

| Item | Value |
|---|---|
| Layers / thickness | 2 layers, 1.6 mm |
| Finish | black mask, HASL |
| Assembly | JLCPCB; 4 Arduino headers (J1–J4) hand-soldered |
| Sensor | TMP75 (I²C) |
| MOSFET | VBsemi IRLB8721PBF-VB |

## Hardware

| Block | Parts | Arduino pin |
|---|---|---|
| Power LED | LED1 green 0805, R1 560 Ω, on +3V3 | always on |
| User LED | LED2 HL-PSC-2012U36FC, R5 560 Ω, on +3V3 | D8 (active low) |
| Temperature sensor | U1 TMP75AIDR, R2–R4 10 kΩ pull-ups to +3V3, C2 100 nF | A4/SDA, A5/SCL, ALERT on D2 |
| MOSFET output | Q1 IRLB8721PBF, R6 0 Ω gate, R7 10 kΩ pull-down, D1 S1A-13-F flyback, C4 100 nF, header J5 | D6 |
| Servo 1 / Servo 2 | J6 / J7 3-pin headers, C5 / C6 100 nF | D4 / D7 |
| External power | J9 2-pin input, C1 100 nF | +V_EXT |
| Power select | J8 3-pin jumper (+5V or +V_EXT → HDR_PWR), C3 100 µF | feeds servos + MOSFET load |
| Headers | J1 (8-pin power), J2 (6-pin analog), J3 (8-pin), J4 (10-pin) | Arduino Uno R3 layout |

Also needed for bring-up: male headers (2 × 8, 1 × 10, 1 × 6 pin), a jumper cap for J8, an SG90, a 5 V adapter and a small load for the MOSFET.

## Build and run

- `hardware/`: EasyEDA schematic and PCB source. Open them in EasyEDA Standard (File → Open → EasyEDA Source), then generate Gerbers, BOM and pick-and-place to order from JLCPCB.
- `fpga/`: Quartus bring-up designs (LED, TMP75 read, servo sweep, MOSFET switch).

## Verification

Bring-up order:
1. 3.3 V and 5 V not shorted to GND
2. user LED
3. read the TMP75 over I²C from the FPGA
4. sweep a servo
5. switch a load through the MOSFET

## Photos and captures

### PCB render

![PCB render, top](docs/img/pcb-top.png)

### Schematic

![Schematic](docs/img/schematic.png)

<!-- servo / MOSFET load in use goes here -->

## Credits

Based on Robert Feranec's Arduino shield course.

## Repo layout

```
hardware/  EasyEDA source, schematic PDF, Gerbers, BOM, pick-and-place
fpga/      Quartus bring-up designs
docs/      bring-up checklist, captures, photos
```
