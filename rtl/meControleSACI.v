// =============================================================================
// SACI Processor Control Unit — Gate-Level Structural Verilog
// Author: Heitor Lima Pedroso (Computer Engineering, UFRGS - 2026/2)
//
// Description:
//   Gate-level reconstruction of the finite state machine (meControleSACI)
//   for the SACI (Simple Architecture of Computer Instructions) processor,
//   originally designed by Prof. Dr. Andre Reis (UFRGS / InPlace Design Automation).
//
// Constraints:
//   - Combinational logic built strictly with primitive gates: and, or, not, buf.
//   - No behavioral assign statements or composite gates (e.g., nor) in the FSM.
//   - State register instantiated externally via reg3 (3 discrete ffdrse flip-flops).
// =============================================================================


// -----------------------------------------------------------------------------
// [1/4] Top-level Control Unit (meControleSACI)
// Connects the 4 FSM blocks:
//   - reg3          : 3-bit synchronous state register (3x ffdrse)
//   - ccpe          : Next-state combinational logic
//   - ccsaida_moore : Moore outputs (dependent only on current state ea[2:0])
//   - ccsaida_mealy : Mealy outputs (dependent on ea[2:0], inst[7:4], zin, nin)
// Note: Only the upper nibble inst[7:4] (OpCode) enters the FSM; inst[3:0]
//       feeds the ALU directly in the SACI datapath.
// -----------------------------------------------------------------------------
module meControleSACI(ck, r, inst,
            SelPC, EnPC, SelMem, EnRIM,
            EnAC, EnROU, SelOU, Write, oEA, zin, nin);
    input ck, r, zin, nin;
    input [7:0] inst;
    output SelPC, EnPC, SelMem, EnRIM, EnAC, EnROU, SelOU, Write;
    output [2:0] oEA;

    wire [2:0] pe;
    wire [2:0] ea;

    // Sequential block: 3-bit state register (3 individual ffdrse instances)
    reg3 regEstado(.d(pe), .clk(ck),
                   .rst(r), .set(1'b0),
                   .enable(1'b1), .q(ea));

    // Combinational block 1: Next-state logic
    ccpe calculaPE(.inst(inst[7:4]), .ea(ea), .pe(pe));

    // Combinational block 2: Moore control signals
    ccsaida_moore calculaSaidaMoore(.ea(ea),
                                    .EnRIM(EnRIM), .SelMem(SelMem),
                                    .Write(Write), .EnROU(EnROU),
                                    .SelOU(SelOU));

    // Combinational block 3: Mealy control signals
    ccsaida_mealy calculaSaidaMealy(.inst(inst[7:4]), .ea(ea),
                                    .zin(zin), .nin(nin),
                                    .SelPC(SelPC), .EnPC(EnPC),
                                    .EnAC(EnAC));

    // Structural routing for current-state debug output oEA (replaces assign)
    buf(oEA[0], ea[0]);
    buf(oEA[1], ea[1]);
    buf(oEA[2], ea[2]);
endmodule


// -----------------------------------------------------------------------------
// [2/4] Next-State Combinational Circuit (ccpe) — 29 primitive gates
// Implements the 4-layer gate-level transition logic from (ea[2:0], inst[3:0])
// to pe[2:0], replacing behavioral ternary expressions with minterms.
// -----------------------------------------------------------------------------
module ccpe(inst, ea, pe);
    input [3:0] inst;  // OutMem[7:4] (OpCode)
    input [2:0] ea;    // Current state
    output [2:0] pe;   // Next state

    wire e0, e1;
    wire ne0, ne1, ne2;
    wire i0, i1, i2, i3;
    wire ni0, ni1, ni2, ni3;
    wire e000, e001, e011;
    wire op_arith, op_sta, op_jmp, op_jz, op_jn;
    wire t_arith, t_sta, t_jmp, t_jz, t_jn;

    // Layer 1: State (ea) and OpCode (inst) literals
    // Note: e2 is omitted since all 1XX states return unconditionally to 000
    buf(e0, ea[0]);   not(ne0, ea[0]);
    buf(e1, ea[1]);   not(ne1, ea[1]);
                      not(ne2, ea[2]);

    buf(i0, inst[0]); not(ni0, inst[0]);
    buf(i1, inst[1]); not(ni1, inst[1]);
    buf(i2, inst[2]); not(ni2, inst[2]);
    buf(i3, inst[3]); not(ni3, inst[3]);

    // Layer 2A: Required state minterms
    and(e000, ne2, ne1, ne0); // 000: Instruction fetch
    and(e001, ne2, ne1,  e0); // 001: ARITH+LDA cycle 1 -> transitions to 010
    and(e011, ne2,  e1,  e0); // 011: STA cycle 1       -> transitions to 100

    // Layer 2B: OpCode cubes/minterms
    // Note: i0 is physically omitted in op_arith (100X) and op_sta (101X)
    // to implement don't-care minimization directly in hardware
    and(op_arith,  i3, ni2, ni1);      // 100X (ARITH + LDA)
    and(op_sta,    i3, ni2,  i1);      // 101X (STA)
    and(op_jmp,   ni3,  i2, ni1, ni0); // 0100 (JMP)
    and(op_jz,    ni3,  i2, ni1,  i0); // 0101 (JZ)
    and(op_jn,    ni3,  i2,  i1, ni0); // 0110 (JN)

    // Layer 3: State transition terms from 000
    and(t_arith, e000, op_arith); // pe = 001
    and(t_sta,   e000, op_sta);   // pe = 011
    and(t_jmp,   e000, op_jmp);   // pe = 101
    and(t_jz,    e000, op_jz);    // pe = 110
    and(t_jn,    e000, op_jn);    // pe = 111

    // Layer 4: Output equations for pe[2:0]
    // e011 drives pe[2] for 011 -> 100 (STA cycle 2)
    // e001 drives pe[1] for 001 -> 010 (ARITH+LDA cycle 2)
    or(pe[2], t_jmp,   t_jz,  t_jn, e011);
    or(pe[1], t_sta,   t_jz,  t_jn, e001);
    or(pe[0], t_arith, t_sta, t_jmp, t_jn);
endmodule


// -----------------------------------------------------------------------------
// [3/4] Moore Output Circuit (ccsaida_moore) — 17 primitive gates
// Generates control signals dependent exclusively on the current state ea[2:0].
// -----------------------------------------------------------------------------
module ccsaida_moore(ea, EnRIM, SelMem, Write, EnROU, SelOU);
    input [2:0] ea;
    output EnRIM, SelMem, Write, EnROU, SelOU;

    wire e0, e1, e2;
    wire ne0, ne1, ne2;
    wire e000, e001, e010, e011, e100;
    wire nSelMem;

    // State literals
    buf(e0, ea[0]); not(ne0, ea[0]);
    buf(e1, ea[1]); not(ne1, ea[1]);
    buf(e2, ea[2]); not(ne2, ea[2]);

    // Required state minterms (000 through 100)
    and(e000, ne2, ne1, ne0);
    and(e001, ne2, ne1,  e0);
    and(e010, ne2,  e1, ne0);
    and(e011, ne2,  e1,  e0);
    and(e100,  e2, ne1, ne0);

    // 1. EnRIM = e001 + e011 (latches immediate address in RIM)
    or(EnRIM, e001, e011);

    // 2. SelMem = !(e010 + e100) (0 only in states reading/writing via RIM)
    or(nSelMem, e010, e100);
    not(SelMem, nSelMem);

    // 3. Write = e100 (writes AC to memory in STA cycle 2)
    buf(Write, e100);

    // 4. EnROU = e000 (latches OutMem[3:0] into OpUlaReg on instruction fetch)
    buf(EnROU, e000);

    // 5. SelOU = !e000 (0 during fetch for 1-cycle ops; 1 otherwise / don't care)
    not(SelOU, e000);
endmodule


// -----------------------------------------------------------------------------
// [4/4] Mealy Output Circuit (ccsaida_mealy) — 28 primitive gates
// Generates control signals dependent on current state, OpCode, and ALU flags
// (zin, nin). Replaces original NOR detectors using De Morgan's Law.
// -----------------------------------------------------------------------------
module ccsaida_mealy(inst, ea, zin, nin, SelPC, EnPC, EnAC);
    input [3:0] inst;  // OutMem[7:4] (OpCode)
    input [2:0] ea;    // Current state
    input zin, nin;    // Zero and Negative flags from AC
    output SelPC, EnPC, EnAC;

    wire e0, e1, e2;
    wire ne0, ne1, ne2;
    wire i1;
    wire ni0, ni1, ni2, ni3;
    wire e000, e010, e100, e101, e110, e111;
    wire instHLT, instNOT_INC_NEG;
    wire jz_taken, jn_taken, nSelPC;
    wire hlt_ativo, nEnPC;
    wire enac_1ciclo;

    // State literals
    buf(e0, ea[0]); not(ne0, ea[0]);
    buf(e1, ea[1]); not(ne1, ea[1]);
    buf(e2, ea[2]); not(ne2, ea[2]);

    // OpCode literals for De Morgan detectors (0010 and 0000)
                      not(ni0, inst[0]);
    buf(i1, inst[1]); not(ni1, inst[1]);
                      not(ni2, inst[2]);
                      not(ni3, inst[3]);

    // Required state minterms
    and(e000, ne2, ne1, ne0);
    and(e010, ne2,  e1, ne0);
    and(e100,  e2, ne1, ne0);
    and(e101,  e2, ne1,  e0);
    and(e110,  e2,  e1, ne0);
    and(e111,  e2,  e1,  e0);

    // De Morgan replacement of original NOR gates
    // instHLT         = !i3 & !i2 &  i1 & !i0 (OpCode 0010)
    and(instHLT,         ni3, ni2,  i1, ni0);
    // instNOT_INC_NEG = !i3 & !i2 & !i1 & !i0 (OpCode 0000)
    and(instNOT_INC_NEG, ni3, ni2, ni1, ni0);

    // 1. SelPC: 0 when a jump is taken (JMP, JZ with zin=1, JN with nin=1)
    and(jz_taken, e110, zin);
    and(jn_taken, e111, nin);
    or(nSelPC, e101, jz_taken, jn_taken);
    not(SelPC, nSelPC);

    // 2. EnPC: 0 only on HLT in state 000, ARITH+LDA cycle 2 (010), and STA cycle 2 (100)
    and(hlt_ativo, e000, instHLT);
    or(nEnPC, hlt_ativo, e010, e100);
    not(EnPC, nEnPC);

    // 3. EnAC: 1 in state 000 for NOT/INC/NEG and in state 010 for ARITH+LDA
    and(enac_1ciclo, e000, instNOT_INC_NEG);
    or(EnAC, e010, enac_1ciclo);
endmodule
