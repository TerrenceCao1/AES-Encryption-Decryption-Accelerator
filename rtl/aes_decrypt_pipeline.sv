// Fully Pipelined AES-128 Decryptor: 1 block/cycle throughput, with 11 cycle latency
//   stage 0    : AddRoundKey
//   stage 1-9  : InvShiftRows, InvSubBytes, AddRoundKey(rk[10-n]), InvMixColumns
//   stage 10   : InvShiftRows, InvSubBytes, AddRoundKey(rk0) 

module aes_decrypt_pipeline
    import aes_helper::*;
(
    input logic   clk,
    input logic   rst_n,
    input block_t round_keys[11],
    input logic   in_valid,
    input block_t in_data,

    output logic   out_valid,
    output block_t out_data
);

    state_t st[11];
    logic [10:0] vld;

    always_ff @(posedge clk) st[0] <= blk2st(in_data) ^ blk2st(round_keys[10]);

    for (genvar r = 1; r <= 9; r++) begin : g_round
        always_ff @(posedge clk)
            st[r] <= inv_mix_columns(
                inv_sub_bytes(inv_shift_rows(st[r-1]))
            ) ^ blk2st(
                round_keys[10-r]
            );
    end

    always_ff @(posedge clk) begin
        st[10] <= inv_sub_bytes(inv_shift_rows(st[0])) ^ blk2st(round_keys[0]);
    end

    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n) vld <= '0;
        else vld <= {vld[9:0], in_valid};

    assign out_valid = vld[10];
    assign out_data  = st2blk(st[10]);



endmodule
