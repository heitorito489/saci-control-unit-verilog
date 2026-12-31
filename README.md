# SACI Processor Control Unit — Gate-Level Structural Verilog & Digital Schematics

Gate-level reconstruction of the finite state machine (`meControleSACI`) for the **SACI** (*Simple Architecture of Computer Instructions*) educational microprocessor, developed as the final project for the *Digital Circuit Design* (*Projeto de Circuitos Digitais*) course at **UFRGS** (2026/2).

## Overview

The goal of this project was to replace the high-level behavioral description of the SACI control unit (`assign` statements, ternary expressions, and `nor` gates) with a **1-to-1 structural gate-level implementation** using strictly primitive logic gates (`and`, `or`, `not`, `buf`) and a 3-bit state register composed of three discrete `ffdrse` flip-flops, while preserving the original datapath interface and Pitanga S-Board pinout.

### Architecture (4-Block FSM)

The control unit is partitioned into four modules:

1. **`ccpe` (Next-State Logic):** Computes `pe[2:0]` from current state `ea[2:0]` and `inst[7:4]` (OpCode).
2. **`reg3` (State Register):** Three discrete `ffdrse` flip-flops sharing clock (`ck`) and reset (`r`) to close the synchronous state loop.
3. **`ccsaida_moore` (Moore Outputs):** Generates `EnRIM`, `SelMem`, `Write`, `EnROU`, and `SelOU` exclusively from `ea[2:0]`.
4. **`ccsaida_mealy` (Mealy Outputs):** Generates `SelPC`, `EnPC`, and `EnAC` from `ea[2:0]`, `inst[7:4]`, and the ALU flags `zin` and `nin`.

## Key Design Decisions

- **Hardware Don't-Care Minimization:** In `ccpe`, input bit `i0` is physically omitted from `op_arith` (`100X`) and `op_sta` (`101X`) so don't-care conditions are realized directly in hardware without relying on behavioral `==` matching.
- **De Morgan's Law Substitution:** The original `nor` opcode detectors for `HLT` (`0010`) and `NOT/INC/NEG` (`0000`) were transformed into pure `and` + `not` gate networks.
- **Zero-Inversion Optimization:** Signals active in most states (`SelMem` and `EnPC`) are synthesized by OR-ing their `0`-cases and inverting once at the output:
  - `SelMem = !(e010 + e100)`
  - `EnPC = !(hlt_ativo + e010 + e100)`

## Primitive Gate Inventory

| Module | Type | Primitive Gates (`and`, `or`, `not`, `buf`) | Notes |
| :--- | :--- | :---: | :--- |
| `meControleSACI` | Top-level FSM | 3 | 3× `buf` for `oEA[2:0]` + `reg3` (3× `ffdrse`) |
| `ccpe` | Combinational | 29 | 4-layer minterm/cube transition network |
| `ccsaida_moore` | Combinational | 17 | 5 state minterms (`e000`–`e100`) |
| `ccsaida_mealy` | Combinational | 28 | 6 state minterms + De Morgan opcode detectors |
| **Total** | | **77** | **Zero `assign` statements inside FSM logic** |

## Verification

1. **Boolean Derivation:** Truth tables and minimized equations derived by hand from the SACI instruction set and 1/2/3-cycle execution paths.
2. **Schematic Simulation:** All four modules built, annotated 1-to-1 with their corresponding Verilog lines, and debugged in the **Digital** logic simulator.
3. **Platform Validation:** Integrated into the SACI processor top-level and verified on the **Pitanga S-Board**.

## Viewing the `.dig` Schematics

The files inside `digital/` are native to **[Digital](https://github.com/hneemann/digital)**, an open-source digital logic designer and circuit simulator created by Helmut Neemann (requires Java / JRE 8+). GitHub displays `.dig` files as raw XML; to view, interact with, or simulate the schematics, download the files and open them locally in Digital.

*(Quick visual previews of all four schematics are already available in the presentation PDF inside `docs/`.)*

## Repository Structure

`
saci-control-unit-verilog/
├── rtl/
│   └── meControleSACI.v            # Gate-level structural Verilog (4 FSM modules)
├── digital/
│   ├── ccpe.dig                    # Next-state circuit schematic
│   ├── ccsaida_moore.dig           # Moore output schematic
│   ├── ccsaida_mealy.dig           # Mealy output schematic
│   └── meControleSACI.dig          # Full FSM integration with reg3
Maquina_de_Controle_SACI.pdf # Final presentation slides `

## Credits & Copyright Notice

The SACI microprocessor architecture, datapath modules (saci_pitanga, ula_pit, memoria_pit, reg8_pit, reg3, ffdrse, etc.), and Pitanga S-Board pinout are authored and copyrighted by Prof. Dr. André Reis (UFRGS / InPlace Design Automation).

To respect the original copyright, the base datapath and board mapping files are not redistributed in this repository. Only the student-authored gate-level control unit (meControleSACI and its combinational submodules), Digital schematics, and presentation documentation are published here.
