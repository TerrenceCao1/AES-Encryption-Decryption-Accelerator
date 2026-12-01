// Iterative AES-128 key expansion - one round key per cycle (10 round keys total)
// This turns the 128-bit (4 word) key into a linear array of 176 bytes (44 words)

module aes_key_expand
    import aes_helper::*;
(
    input  logic   clk,
    input  logic   rst_n,
    input  logic   key_load,
    input  block_t key_in,
    output block_t round_keys[11],
    output logic   key_ready
);

    localparam byte_t RCON[10] = '{
        8'h01,
        8'h02,
        8'h04,
        8'h08,
        8'h10,
        8'h20,
        8'h40,
        8'h80,
        8'h1b,
        8'h36
    };

    logic [3:0] idx;
    logic busy;

    assign key_ready = ~busy;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy <= 1'b0;
            idx  <= '0;
        end else if (key_load) begin
            busy <= 1'b1;
            idx  <= '0;
        end else if (busy) begin
            if (idx == 4'd9) busy <= 1'b0;
            idx <= idx + 4'd1;
        end
    end

    always_ff @(posedge clk) begin
        if (key_load) round_keys[0] <= key_in;
        else if (busy) round_keys[idx+4'd1] <= next_round_key(round_keys[idx], RCON[idx]);
    end

endmodule
