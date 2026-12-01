// Fully Pipelined AES-128 encryptor: 1 block/cycle throughput, with 11 cycle latency
//   stage 0    : AddRoundKey
//   stage 1-9  : SubBytes, ShiftRows, MixColumns, AddRoundKey
//   stage 10   : SubBytes, ShiftRows, AddRoundKey

module aes_encrypt_pipeline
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

    always_ff @(posedge clk) st[0] <= blk2st(in_data) ^ blk2st(round_keys[0]);

    for (genvar r = 1; r <= 9; r++) begin : g_round
        always_ff @(posedge clk)
            st[r] <= mix_columns(
                shift_rows(sub_bytes(st[r-1]))
            ) ^ blk2st(
                round_keys[r]
            );
    end

    always_ff @(posedge clk) begin
        st[10] <= shift_rows(sub_bytes(st[9])) ^ blk2st(round_keys[10]);
    end

    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n) vld <= '0;
        else vld <= {vld[9:0], in_valid};

    assign out_valid = vld[10];
    assign out_data  = st2blk(st[10]);



endmodule
