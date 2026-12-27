# PS/2 Keyboard to UART

A CE 433 lab: a keyboard plugged into the Basys 3 USB host port (the
on-board PIC24 presents it to the FPGA as PS/2) is read in Verilog, and
each key is sent as an ASCII character over the board's USB-UART at
9600 baud.

## Modules

- `ps2_keyboard_rx.v` (`USB_keyboard`): Receives one 11-bit PS/2 frame on the
  falling edge of the PS/2 clock; outputs the byte, or `0x00` if odd parity
  fails.
- `scancode_to_ascii.v` (`scancode_to_ascii`): `case` table from set-2 make
  codes to lower-case letters, digits, space, Enter, Backspace, Tab and common
  punctuation.
- `uart_tx_ctrl.v` (`UART_tx_ctrl`): 8N1 transmitter, 9600 baud from the 100 MHz
  clock.
- `top_keyboard_to_uart.v` (`USB_keyboard_uart_top`): Skips `0xF0` break codes,
  converts the make code, sends it over UART; LEDs show the last scan code and
  its ASCII value.
- `keyboard_to_seven_segment.v` (`USB_keyboard_app`): Earlier lab step: when a
  key is released (`F0` + code), keys 1 to 8 toggle LEDs 0 to 7, and LEDs 15 to
  8 show the last key code. No seven-segment output despite the name.
- `tb_*.v`: Simulation testbenches for the two top-levels.

Constraints for both top-levels are in `constraints/` (PS/2 on C17/B17,
UART TX on A18).

## What was checked

The testbench `tb_keyboard_to_uart.v` sends seven key strokes and reads the same
seven characters back from the UART line. That is simulation only: the
repository has no record of this path running on the board, and the PS/2 pins are
used without synchronizers.
