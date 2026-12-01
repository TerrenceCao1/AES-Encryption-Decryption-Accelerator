# Pipelined AES-128 Encryption/Decryption Accelerator

A high-throughput, fully pipelined **AES-128** symmetric-key cryptographic core implemented in **SystemVerilog**, supporting both encryption and decryption over a 128-bit datapath.

---

## Overview

This project implements the NIST FIPS 197 Advanced Encryption Standard (AES-128) in hardware. Unlike iterative (1-round-per-cycle) designs that take 10–11 clock cycles to process a single 128-bit block, this core unrolls all 10 rounds into a linear pipeline. Once the pipeline is filled, the accelerator accepts and outputs **one 128-bit block per clock cycle**, making it suited for high-bandwidth streaming modes such as **CTR** and **ECB** (or interleaved multi-stream CBC).

### Key Features
* **128-bit block size & 128-bit key size** (10 transformation rounds).
* **Unified Encryption & Decryption** using the Equivalent Inverse Cipher so both modes share a symmetrical pipeline structure. (If you look at the encrypt/decrypt pipelines HDL, they are almost identical)
* **Fully Pipelined Datapath** achieving a steady-state initiation interval of `II = 1` cycle.
* **Pipelined Key Expansion** generating and aligning round keys ($K_0$–$K_{10}$) on the fly without stalling the data path.
* **Synthesizable SystemVerilog** with clean `valid`/`ready` handshake signals and self-checking testbenches verified against official NIST test vectors.

---

## General Approach

1. **Equivalent Inverse Cipher for Unified Pipeline Stages:**
   Standard AES decryption executes inverse operations in a different order than encryption (`InvShiftRows` → `InvSubBytes` → `AddRoundKey` → `InvMixColumns`), which complicates sharing pipeline registers. By applying the **Equivalent Inverse Cipher** transformation, decryption follows the exact same structural order as encryption (`InvSubBytes` → `InvShiftRows` → `InvMixColumns` → `AddRoundKey`), requiring only that intermediate round keys ($K_1$–$K_9$) pass through `InvMixColumns` during key expansion.
2. **Stage-by-Stage Pipeline Partitioning:**
   * **Baseline Architecture:** 1 pipeline register stage per AES round (10 round stages + initial `AddRoundKey` stage), targeting ~150–300 MHz on mid-range FPGAs.
   * **Sub-Pipelined Option:** Splitting the S-box (`SubBytes`/`InvSubBytes`) and `MixColumns`/`InvMixColumns` across separate clock boundaries if timing closure requires shorter combinational paths.
3. **Incremental Verification:**
   Each round primitive (`SubBytes`, `ShiftRows`, `MixColumns`, `KeyExpansion`) is unit-tested independently before integrating the full 10-round pipeline and verifying end-to-end encryption/decryption against NIST FIPS 197 Appendix B & C vectors.

---

## High-Level Architecture

```text
                  +-------------------+
  128-bit Key --->|   Key Expansion   |---> Round Keys (K0 .. K10)
                  | (+ InvMixColumns) |     (Cycle-aligned to stages)
                  +-------------------+
                            |
                            v
  128-bit Data -->[ K0 AddRoundKey ]
                            |
                     [ Round 1 Reg ]   (SubBytes/InvSubBytes -> ShiftRows/InvShiftRows
                            |           -> MixColumns/InvMixColumns -> AddRoundKey)
                     [ Round 2 Reg ]
                            |
                           ...
                            |
                     [ Round 9 Reg ]
                            |
                     [ Round 10 Reg ]  (SubBytes/InvSubBytes -> ShiftRows/InvShiftRows
                            |           -> AddRoundKey; MixColumns bypassed)
                            v
                  128-bit Cipher/Plaintext
```

## Next Steps:

- UART or Ethernet front end to connect to PC and encrypt data live to and from computer.
- Randomized Testbench against a software reference.
- Adding more pipeline stages (within each round rather than just one stage per round).
