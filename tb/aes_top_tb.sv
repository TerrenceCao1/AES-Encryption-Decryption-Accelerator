`timescale 1ns / 1ps

module aes_top_tb
    import aes_helper::*;
();

    logic clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    logic key_load = 0, key_ready, in_valid = 0, in_decrypt = 0, out_valid, out_decrypt;
    block_t key_in, in_data, out_data;

    aes_top dut (.*);

    // Expected value
    typedef struct {
        block_t data;
        bit dec;
    } exp_t;

    exp_t expq[$];
    int errors = 0, checked = 0;

    // Output checker
    always @(posedge clk)
        if (out_valid) begin
            exp_t e;
            if (expq.size() == 0) begin
                $display("FAIL: unexpected output");
                errors++;
            end else begin
                e = expq.pop_front();
                checked++;
                if (out_data !== e.data || out_decrypt !== e.dec) begin
                    $display("FAIL: got %h (dec=%0b) exp %h (dec=%0b)", out_data, out_decrypt,
                             e.data, e.dec);
                    errors++;
                end
            end
        end

    task automatic load_key(input block_t k);
        @(negedge clk);
        key_in   = k;
        key_load = 1;
        @(negedge clk);
        key_load = 0;
        wait (key_ready);
        @(negedge clk);
    endtask

    task automatic issue(input block_t d, input bit dec, input block_t expected);
        @(negedge clk);
        in_valid = 1;
        in_decrypt = dec;
        in_data = d;
        begin
            exp_t e;
            e.data = expected;
            e.dec  = dec;
            expq.push_back(e);
        end
    endtask

    task automatic idle(int n);
        @(negedge clk);
        in_valid = 0;
        repeat (n) @(negedge clk);
    endtask

    // From the FIPS-197 Appendix C.1 Reference Blocks
    // K -> key
    // P -> plain
    // C -> cypher
    localparam block_t K1 = 128'h000102030405060708090a0b0c0d0e0f;
    localparam block_t P1 = 128'h00112233445566778899aabbccddeeff;
    localparam block_t C1 = 128'h69c4e0d86a7b0430d8cdb78070b4c55a;
    localparam block_t K2 = 128'h2b7e151628aed2a6abf7158809cf4f3c;
    localparam block_t P2 = 128'h3243f6a8885a308d313198a2e0370734;
    localparam block_t C2 = 128'h3925841d02dc09fbdc118597196a0b32;

    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1;

        // Check that S-Box works
        if (SBOX[8'h00] !== 8'h63 || SBOX[8'h53] !== 8'hed || INV_SBOX[8'h63] !== 8'h00) begin
            $display("FAIL: sbox");
            errors++;
        end

        load_key(K1);
        issue(P1, 0, C1);
        issue(C1, 1, P1);
        issue(P1, 0, C1);
        issue(C1, 1, P1);
        idle(14);

        load_key(K2);
        issue(P2, 0, C2);
        issue(C1, 1, P2);
        issue(P2, 0, C2);
        issue(C2, 1, P2);
        idle(14);

        $display("%s: %0d blocks checked, %0d errors", errors ? "FAILED" : "PASSED", checked,
                 errors);
        $finish;
    end
endmodule
