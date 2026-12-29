# Basys 3 FPGA Projects (CE 433)

This is coursework: Verilog labs from CE 433 Embedded Devices at Fort Lewis
College, built for the Digilent Basys 3 (Xilinx Artix-7 XC7A35T) in Vivado. The
final project is a heart-rate monitor. The other six folders are an HD44780 LCD
driver, traffic-light controllers, a PS/2 keyboard to UART path, an
XADC-to-Arduino serial link checked on an oscilloscope, and two PicoBlaze
soft-processor labs.

The heart-rate monitor, the XADC link and the interrupt counters were run on the
board; their folders have photos, scope captures and demo clips. There is no board record
here for the LCD driver, the traffic lights or the keyboard path.

<p align="center">
<img src="pmod-oled-system/docs/heart_rate.jpg" alt="Heart-rate monitor on a Basys 3, with 80 BPM on the OLED" width="46%"/>
&nbsp;
<img src="xadc-spi-bridge/docs/scope_sck_vs_ss.png" alt="Oscilloscope capture of SCK and SS from the XADC link" width="46%"/>
</p>

## Projects

| Folder | What it is |
| --- | --- |
| [`pmod-oled-system/`](pmod-oled-system/README.md) | **Final project.** Pulse sensor to XADC to PicoBlaze, with heart rate and waveform on an OLED and the raw samples sent to an Arduino. Also an a² + b² system with an LCD. |
| [`picoblaze-interrupts/`](picoblaze-interrupts/README.md) | PicoBlaze program driven only by interrupts. It counts button presses, or pulses from a function generator. |
| [`lcd-driver/`](lcd-driver/README.md) | 8-bit-interface driver for a 16x2 HD44780-type LCD, with four lab top-levels (switch-selected words, a fixed message, ASCII codes, a 3-bit add/subtract display). |
| [`traffic-light-fsm/`](traffic-light-fsm/README.md) | Five versions of one six-state, two-road traffic light, from a counter with gate equations to an FSM with a rush-hour switch. |
| [`usb-keyboard-uart/`](usb-keyboard-uart/README.md) | PS/2 receiver with parity check, scan-code-to-ASCII table and a 9600-baud UART transmitter. |
| [`xadc-spi-bridge/`](xadc-spi-bridge/README.md) | Reads the XADC and shifts the upper byte out to an Arduino on SCK/SS/MOSI lines at 500 Hz; the Arduino reads the bits in software. |
| [`picoblaze-softcore/`](picoblaze-softcore/README.md) | PicoBlaze (KCPSM6) system that reads two numbers from switches, computes a² + b² in assembly and shows it on the seven-segment display and LEDs. |

## Simulate without a board

On Ubuntu 24.04, from the top of the repository:

```bash
sudo apt install iverilog

# types a, b, 1, space, Enter, h, i and reads them back from the UART line
iverilog -g2005 -s tb_USB_keyboard_uart -o kb.vvp usb-keyboard-uart/src/*.v
vvp kb.vvp

# prints the lights of the switched version, rush off and then on
iverilog -g2005 -s trafficlight_tb -o tl.vvp traffic-light-fsm/src/*.v
vvp tl.vvp
```

The [CI workflow](.github/workflows/ci.yml) runs both and checks the output. It
also runs the interrupt counter's program on the PicoBlaze core
([how](picoblaze-interrupts/README.md#simulate-it)), and lints the keyboard path,
the serial transmitter, the LCD driver and the traffic lights with Verilator. It
does not cover the XADC link, the heart-rate monitor or the a² + b² system.

## Build for the board

This needs Vivado. Create a project for `xc7a35tcpg236-1`, add the files below
and one `.xdc`, then synthesize, implement and program.

- `lcd-driver`: all of `src/`; pick one `taskN_top` as the top module.
- `traffic-light-fsm`: all of `src/`; pick one `taskN_top`. The folder has no
  `.xdc`, so take the pins from [`docs/basys3_pinout.md`](docs/basys3_pinout.md).
- `usb-keyboard-uart`: all of `src/`, and the `.xdc` named after the top you
  pick.
- `xadc-spi-bridge`: `spi_leader_transmitter.v` and only one of the two
  `xadc_spi_top*.v` files, because both define `XADCdemo`. Generate
  `xadc_wiz_0` in Vivado's IP catalog.
- `picoblaze-softcore`: `pico_btn.v`, `debounce.v`, `seven_segment_mux.v`,
  `kcpsm6.v`, and the `btn_rom.v` you get by assembling `btn_rom.psm` with
  Xilinx's KCPSM6 assembler. `ROM_form.v` and `kcpsm6_design_template.v` are
  templates and do not compile.
- `pmod-oled-system`: the heart-rate monitor also needs three Digilent files and
  an XADC core. The a² + b² system with the LCD needs files from two other
  folders. The folder's README lists them.
- `picoblaze-interrupts`: one top-level, `prog.v`, `kcpsm6.v` from
  `picoblaze-softcore/src/` and the `.xdc` with the same name as the top.

## Limits and what was not checked

- The simulations do not cover synthesis, timing or pins.
- The keyboard path did not compile until its missing `module` line was added.
  The repaired file has been simulated, not run on the board.
- Only the pulse counter's input goes through a synchronizer. The PS/2 pins,
  buttons and switches go straight into the logic, and so do the signals between the
  100 MHz and 500 Hz clocks. Simulation does not show the faults this can cause.

## Third-party code

These files are not under my MIT License. [LICENSE](LICENSE) lists each one.

- **Xilinx:** `kcpsm6.v`, `kcpsm6_design_template.v`, `ROM_form.v` and the
  generated program ROMs (`top.v`, `btn_rom.v`, `prog.v`). Their headers call them
  confidential and proprietary, and those terms apply.
- **Pong P. Chu, *FPGA Prototyping by Verilog Examples*:** `debounce.v` and
  `seven_segment_mux.v` are unchanged listings; `pico_btn.v` and the
  `btn_rom*.psm` programs are modified ones. Neither the files nor the book's
  page state a license.
- **Digilent:** four of the constraint files start from the Basys 3 master
  XDC (MIT, Copyright 2017 Digilent). The two `xadc_spi_top*.v` files start from
  the Basys 3 XADC demo, and `uart_tx_ctrl.v` follows Digilent's
  `UART_TX_CTRL.vhd`; neither has a license file.

Comments in two LCD top-levels mention a textbook's LCD code without naming the
book.

## License

The rest is under the [MIT License](LICENSE).
