// Iterative AES-128 key expansion - one round key per cycle (10 round keys total)
// This turns the 128-bit (4 word) key into a linear array of 176 bytes (44 words)

module aes_key_expand
    import aes_pkg::*;
(
    input  logic   clk,
    input  logic   rst_n,
    input  logic   key_load,
    input  block_t key_in,
    output block_t round_keys[11],
    output logic   key_ready
);

endmodule
