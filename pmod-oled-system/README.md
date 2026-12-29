# Heart-rate monitor: PicoBlaze, XADC and PmodOLED

My CE 433 final project. A finger pulse sensor feeds the FPGA's
analog-to-digital converter (XADC). A PicoBlaze (KCPSM6) soft processor finds
the beats, works out beats per minute (BPM) and draws the number and the
waveform on a Digilent PmodOLED. The raw samples also go to an Arduino, which
plots them on a PC.

<p align="center">
<img src="docs/heart_rate.jpg" alt="Basys 3 with a PmodOLED that reads HR: 80 BPM" width="70%"/>
</p>

Demo clips (video only):

- [`docs/demo_heart_rate.mp4`](docs/demo_heart_rate.mp4): heart rate
  on the OLED, and the samples plotted on a PC. The sensor itself is not clearly in view.
- [`docs/demo_oled_xadc.mp4`](docs/demo_oled_xadc.mp4): an earlier step. A 1 Hz
  sine from a function generator goes into the XADC and shows on the LEDs.

## How it works

1. Digilent's `OledInit` starts the display, then a small state machine hands
   the display's SPI bus to the PicoBlaze.
2. `top_heart_rate.v` latches each XADC sample and keeps a millisecond timer.
   The processor reads both through input ports.
3. The firmware counts the milliseconds between upward threshold crossings and
   divides 60,000 by that count to get BPM.
4. Separate logic, with no processor involved, shifts the top 8 bits of each
   sample out to the Arduino.

## Files for the heart-rate monitor

- `src/top_heart_rate.v`: top-level design.
- `src/firmware_heart_rate.psm`: the assembly program.
- `constraints/heart_rate.xdc`: pins. OLED on JB, Arduino on JC, sensor on JXADC,
  reset on switch 0.
- `arduino/spi_receiver/spi_receiver.ino`: reads the samples and prints them for
  the serial plotter.

## Build it

These parts are not in this folder:

- `OledInit.v`, `SpiCtrl.v` and `Delay.v`, from Digilent's PmodOLED reference
  design. They are Digilent's code, used unchanged.
- `charLib`, that design's character ROM. The final firmware has its own letters
  and never uses its output, so a stub with the same ports is enough.
- `kcpsm6.v`: use the copy in `../picoblaze-softcore/src/`.
- `firmware_heart_rate.v`: assemble the `.psm` file with Xilinx's KCPSM6
  assembler.
- `xadc_wiz_0`: make it in Vivado's IP catalog, single channel VAUX6, continuous.

## How it was checked

On the board: the first clip above.

In simulation, December 2026: `top_heart_rate.v` ran with the assembled firmware
on the real processor core, with stand-ins for the XADC and the display driver
and a shortened millisecond.

| Simulated beat | Expected | Shown |
| --- | --- | --- |
| Every 800 ms | 75 BPM | 75 BPM |
| Every 500 ms | 120 BPM | 120 BPM |

All 21 samples sent on the Arduino link in the second run matched the input. That
bench is not in the repository.

## Known issues

- The reading is not smoothed, so it jumps from beat to beat. In the clip it goes
  between 72 and 97 BPM within a few seconds. I never compared it with another
  monitor.
- The waveform on the OLED comes out nearly flat. It is easier to see on the PC.
- The first number shown is 72, a starting value in the firmware. A measured
  number appears at the second beat.
- A second threshold crossing less than 256 ms after a beat is not counted, but
  it still restarts the timer. The next BPM then reads too high.
- The threshold is fixed, so a weak signal shows no beats.

## Earlier steps in this folder

- `src/firmware_xadc_to_leds.psm`: Reads the XADC and shows the 16-bit value on
  the LEDs (same as `../picoblaze-softcore/src/firmware.psm`).
- `src/pico_btn.v`, `src/btn_rom.psm`, `src/btn_rom.v`: The a² + b² system from
  `../picoblaze-softcore/` with a 16x2 LCD added. It also needs `debounce.v` and
  `seven_segment_mux.v` from here, `kcpsm6.v` from `../picoblaze-softcore/src/`
  and `lcd_driver.v` from `../lcd-driver/src/`. It has no constraints file here.
- `src/debounce.v`, `src/seven_segment_mux.v`: Textbook listings 6.2 and 4.13.
- `src/kcpsm6_design_template.v`, `src/ROM_form.v`: Xilinx PicoBlaze templates.
