// AES-128 Encrypt/Decrypt Accelerator.
// Usage:
//     - Load key with key_load/key_in. key_ready high ~10 cycles later
//     - Issue one block per cycle (in_valid, in_decrypt, in_data). 
//     - Results emerge 11 cycles later, tagged with out decrypt.
//     - Drain pipeline (wait 11 cycles after last block) before another key.

module aes_top
    import aes_helper::*;
(
    input logic clk,
    input logic rst_n,

    input  logic   key_load,
    input  block_t key_in,
    output logic   key_ready,

    input logic   in_valid,
    input logic   in_decrypt,
    input block_t in_data,

    output logic   out_valid,
    output logic   out_decrypt,
    output block_t out_data
);

    block_t round_keys[11];
    logic enc_v, dec_v;
    block_t enc_d, dec_d;

    aes_key_expand aes_key_expand (
        .clk       (clk),
        .rst_n     (rst_n),
        .key_load  (key_load),
        .key_in    (key_in),
        .round_keys(round_keys),
        .key_ready (key_ready)
    );

    aes_encrypt_pipeline aes_encrypt_pipeline (
        .clk       (clk),
        .rst_n     (rst_n),
        .round_keys(round_keys),
        .in_valid  (in_valid & key_ready & ~in_decrypt),
        .in_data   (in_data),
        .out_valid (enc_v),
        .out_data  (enc_d)
    );

    aes_decrypt_pipeline aes_decrypt_pipeline (
        .clk       (clk),
        .rst_n     (rst_n),
        .round_keys(round_keys),
        .in_valid  (in_valid & key_ready & in_decrypt),
        .in_data   (in_data),
        .out_valid (dec_v),
        .out_data  (dec_d)
    );

    assign out_valid   = enc_v | dec_v;
    assign out_decrypt = dec_v;
    assign out_data    = dec_v ? dec_d : enc_d;
endmodule

