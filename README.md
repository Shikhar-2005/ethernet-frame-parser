# Ethernet Frame Parser (Verilog)

This repository contains an FSM-based Ethernet frame parser written in Verilog, designed to extract critical fields from a byte-wide data stream.

## Features
- **FSM Design:** Sequences through `PREAMBLE -> SFD -> HEADER -> PAYLOAD -> DONE`.
- **Packet Processing:** Extracts destination MAC (6B), source MAC (6B), EtherType (2B), and variable-length payload.
- **Robust State Transitions:** Uses a byte-counter for fixed-length header fields and an external `last_in` signal for length/EtherType-driven payload termination.
- **Dedicated Output Buses:** Outputs parsed fields alongside a `frame_valid` and `payload_valid` strobes for downstream integration.
- **Simulation and Verification:** Includes a self-checking testbench that injects raw Ethernet byte sequences, verifying correct extraction for normal frames, handling invalid preambles, and back-to-back frames with `$display` assertions.

## Directory Structure
- `rtl/`: Contains the Verilog source code (`ethernet_parser.v`).
- `tb/`: Contains the testbench (`tb_ethernet_parser.v`).

## How to Simulate
You can simulate this using Vivado, ModelSim, or open-source tools like Icarus Verilog.
Example with Icarus Verilog:
```bash
iverilog -o sim.vvp rtl/ethernet_parser.v tb/tb_ethernet_parser.v
vvp sim.vvp
```
