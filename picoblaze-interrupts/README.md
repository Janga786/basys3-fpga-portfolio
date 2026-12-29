# PicoBlaze interrupts

CE 433 lab work: a PicoBlaze (KCPSM6) soft processor that does nothing until a
hardware interrupt arrives. Each interrupt toggles LED 0 and adds one to a hex
count on the seven-segment display.

<p align="center">
<img src="docs/pulse_counter.jpg" alt="Basys 3 counting pulses from a function generator on its seven-segment display" width="60%"/>
</p>

Demo clips, recorded on the board:

- [`docs/demo_button_counter.mp4`](docs/demo_button_counter.mp4): the center
  button drives the count from 0 to F and back to 0.
- [`docs/demo_pulse_counter.mp4`](docs/demo_pulse_counter.mp4): a 0.5 Hz square
  wave from a function generator drives it instead.

## Files

| File | What it does |
| --- | --- |
| `src/prog.psm` | The assembly program: set-up, an empty main loop and the interrupt routine. |
| `src/prog.v` | The same program as a ROM, written by Xilinx's assembler. |
| `src/top_button_counter.v` | Debounces the button for 10 ms, then raises one interrupt per press. |
| `src/top_pulse_counter.v` | Passes `JA[0]` through a synchronizer, then raises one interrupt per rising edge. |
| `constraints/` | Pins for each top-level. |

The interrupt line stays high until the processor acknowledges it, so an edge is
not lost if the processor is busy.

## Simulate it

The bench runs the assembled program on the real processor core. It sends 20
pulses and checks the count, the LED and the wrap from F to 0. On Ubuntu 24.04,
from the top of the repository:

```bash
sudo apt install iverilog
git clone --depth 1 https://github.com/Xilinx/XilinxUnisimLibrary /tmp/unisim
U=/tmp/unisim/verilog/src
iverilog -g2012 -y $U/unisims -s tb_interrupts -s glbl -o irq.vvp $U/glbl.v \
  picoblaze-interrupts/sim/*.v picoblaze-interrupts/src/top_pulse_counter.v \
  picoblaze-interrupts/src/prog.v picoblaze-softcore/src/kcpsm6.v
vvp irq.vvp
```

## Build for the board

Add one top-level, `prog.v`, `../picoblaze-softcore/src/kcpsm6.v` and the
matching `.xdc`.

## Limits

- The count shows one hex digit, so it wraps after 15.
- In `top_button_counter.v` the button goes into the debouncer without a
  synchronizer.
- Since the clips were recorded, the modules were renamed and the wire
  declarations moved up so that Icarus Verilog accepts the files. The logic is
  the same. The new files were simulated or linted, not run on the board again.
