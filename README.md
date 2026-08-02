# de10-lite-shield

An Arduino-form-factor shield for the DE10-Lite's 3.3 V Arduino header, designed in EasyEDA and assembled by JLCPCB. Based on Robert Feranec's "How to Make Custom Board: Arduino Shield in 2 Hours", redesigned to be 3.3 V-safe.

<!-- photo:start -->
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

| Part | Notes |
|---|---|
| JLC-assembled board | TMP75, IRLB8721PBF-VB, S1A, 100 µF tantalum, 0805 LEDs/resistors/caps |
| Male headers | 2 × 8, 1 × 10, 1 × 6 pin |
| Jumper cap | J8 power select |
| SG90, 5 V adapter, small load | bring-up |

## Build and run

- `hardware/`: EasyEDA source, schematic PDF, Gerbers, BOM and pick-and-place, ready to order from JLCPCB.
- `fpga/`: Quartus bring-up designs (LED, TMP75 read, servo sweep, MOSFET switch).

## Verification

Bring-up order:
1. 3.3 V and 5 V not shorted to GND
2. user LED
3. read the TMP75 over I²C from the FPGA
4. sweep a servo
5. switch a load through the MOSFET

## Photos and captures

<!-- top of the board, plugged into the DE10-Lite, servo or MOSFET load in use -->

## Credits

Based on Robert Feranec's Arduino shield course.

## Repo layout

```
hardware/  EasyEDA source, schematic PDF, Gerbers, BOM, pick-and-place
fpga/      Quartus bring-up designs
docs/      bring-up checklist, captures, photos
```
