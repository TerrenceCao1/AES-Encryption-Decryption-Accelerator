`timescale 1ns / 1ps

module aes_key_expand_tb
    import aes_helper::*;
();

    localparam int TIMEOUT_CYC      = 200;  // max cycles from key_load to key_ready
    localparam int EXPECTED_LATENCY = 10;   // posedges: key_load sampled -> key_ready high
    localparam bit CHECK_LATENCY    = 1;    // set 0 if latency is not part of your spec

    logic clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    logic key_load = 0, key_ready;
    block_t key_in = '0;
    block_t round_keys  [11];

    aes_key_expand dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .key_load  (key_load),
        .key_in    (key_in),
        .round_keys(round_keys),
        .key_ready (key_ready)
    );

    // ------------------------------------------------------------------
    // Expected values
    // ------------------------------------------------------------------
    typedef struct {block_t data[11];} exp_t;

    function automatic exp_t exp_fips_a1();
        exp_t e;
        e.data[0]  = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        e.data[1]  = 128'ha0fafe1788542cb123a339392a6c7605;
        e.data[2]  = 128'hf2c295f27a96b9435935807a7359f67f;
        e.data[3]  = 128'h3d80477d4716fe3e1e237e446d7a883b;
        e.data[4]  = 128'hef44a541a8525b7fb671253bdb0bad00;
        e.data[5]  = 128'hd4d1c6f87c839d87caf2b8bc11f915bc;
        e.data[6]  = 128'h6d88a37a110b3efddbf98641ca0093fd;
        e.data[7]  = 128'h4e54f70e5f5fc9f384a64fb24ea6dc4f;
        e.data[8]  = 128'head27321b58dbad2312bf5607f8d292f;
        e.data[9]  = 128'hac7766f319fadc2128d12941575c006e;
        e.data[10] = 128'hd014f9a8c9ee2589e13f0cc8b6630ca6;
        return e;
    endfunction

    function automatic exp_t exp_zeros();
        exp_t e;
        e.data[0]  = 128'h00000000000000000000000000000000;
        e.data[1]  = 128'h62636363626363636263636362636363;
        e.data[2]  = 128'h9b9898c9f9fbfbaa9b9898c9f9fbfbaa;
        e.data[3]  = 128'h90973450696ccffaf2f457330b0fac99;
        e.data[4]  = 128'hee06da7b876a1581759e42b27e91ee2b;
        e.data[5]  = 128'h7f2e2b88f8443e098dda7cbbf34b9290;
        e.data[6]  = 128'hec614b851425758c99ff09376ab49ba7;
        e.data[7]  = 128'h217517873550620bacaf6b3cc61bf09b;
        e.data[8]  = 128'h0ef903333ba9613897060a04511dfa9f;
        e.data[9]  = 128'hb1d4d8e28a7db9da1d7bb3de4c664941;
        e.data[10] = 128'hb4ef5bcb3e92e21123e951cf6f8f188e;
        return e;
    endfunction

    function automatic exp_t exp_ones();
        exp_t e;
        e.data[0]  = 128'hffffffffffffffffffffffffffffffff;
        e.data[1]  = 128'he8e9e9e917161616e8e9e9e917161616;
        e.data[2]  = 128'hadaeae19bab8b80f525151e6454747f0;
        e.data[3]  = 128'h090e2277b3b69a78e1e7cb9ea4a08c6e;
        e.data[4]  = 128'he16abd3e52dc2746b33becd8179b60b6;
        e.data[5]  = 128'he5baf3ceb766d488045d385013c658e6;
        e.data[6]  = 128'h71d07db3c6b6a93bc2eb916bd12dc98d;
        e.data[7]  = 128'he90d208d2fbb89b6ed5018dd3c7dd150;
        e.data[8]  = 128'h96337366b988fad054d8e20d68a5335d;
        e.data[9]  = 128'h8bf03f233278c5f366a027fe0e0514a3;
        e.data[10] = 128'hd60a3588e472f07b82d2d7858cd7c326;
        return e;
    endfunction

    // ------------------------------------------------------------------
    // Scoreboard / protocol monitor
    // ------------------------------------------------------------------
    exp_t expq[$];
    int errors = 0, keys_loaded = 0, keys_done = 0, checked = 0;
    int cyc = 0, load_cyc = 0;
    logic key_ready_q = 1, key_load_q = 0;

    always @(posedge clk) begin
        cyc++;
        key_ready_q <= key_ready;  // follows key_ready during reset, so reset
        key_load_q  <= key_load;  // release never looks like a "completion"

        if (rst_n) begin
            if (key_load === 1'b1) load_cyc = cyc;

            // Protocol: key_ready must drop the cycle after key_load...
            if (key_load_q && key_ready !== 1'b0) begin
                $display("[%0t] FAIL: key_ready did not drop after key_load", $time);
                errors++;
            end
            // ...and must not drop for any other reason.
            if (key_ready_q && key_ready === 1'b0 && !key_load_q) begin
                $display("[%0t] FAIL: key_ready fell without a key_load", $time);
                errors++;
            end

            // Completion = rising edge of key_ready.
            if (key_ready === 1'b1 && !key_ready_q) begin
                exp_t e;
                if (expq.size() == 0) begin
                    $display("[%0t] FAIL: key_ready rose with no key outstanding", $time);
                    errors++;
                end else begin
                    e = expq.pop_front();
                    if (CHECK_LATENCY && (cyc - load_cyc - 1) != EXPECTED_LATENCY) begin
                        $display("[%0t] FAIL: latency %0d cycles, expected %0d", $time,
                                 cyc - load_cyc - 1, EXPECTED_LATENCY);
                        errors++;
                    end
                    for (int i = 0; i < 11; i++) begin
                        checked++;
                        if (round_keys[i] !== e.data[i]) begin
                            $display("[%0t] FAIL: round key %0d: got %h, exp %h", $time, i,
                                     round_keys[i], e.data[i]);
                            errors++;
                        end
                    end
                    keys_done++;
                end
            end
        end
    end

    // ------------------------------------------------------------------
    // Helpers
    // ------------------------------------------------------------------
    // Pulse key_load for one cycle. If expect_result, queue the expected keys.
    task automatic load_key(input block_t k, input exp_t e, input bit expect_result = 1);
        if (expect_result) begin
            expq.push_back(e);
            keys_loaded++;
        end
        @(negedge clk);
        key_in   = k;
        key_load = 1;
        @(negedge clk);
        key_load = 0;
        key_in   = {4{$urandom()}};  // DUT must have latched the key already
    endtask

    // Block until every expected key has been checked, or time out.
    task automatic wait_done();
        int n = 0;
        while (keys_done < keys_loaded) begin
            @(posedge clk);
            n++;
            if (n > TIMEOUT_CYC) begin
                $display("[%0t] FAIL: timeout, key_ready never rose", $time);
                errors++;
                expq.delete();
                keys_done = keys_loaded;  // resync
            end
        end
    endtask

    task automatic idle(input int n);
        repeat (n) @(negedge clk);
    endtask

    task automatic expect_ready(input bit exp_val, input string what);
        if (key_ready !== exp_val) begin
            $display("[%0t] FAIL: key_ready=%b, expected %b (%s)", $time, key_ready, exp_val, what);
            errors++;
        end
    endtask

    localparam block_t KEY_FIPS = 128'h2b7e151628aed2a6abf7158809cf4f3c;

    // ------------------------------------------------------------------
    // Tests
    // ------------------------------------------------------------------
    initial begin
        // T1: reset -> idle and ready
        repeat (3) @(negedge clk);
        expect_ready(1, "idle during reset");
        rst_n = 1;
        idle(2);
        expect_ready(1, "idle after reset");

        // T2: nothing happens without key_load
        // (the monitor flags any rise/fall of key_ready that has no cause)
        idle(20);

        // T3: FIPS-197 A.1 known-answer test
        $display("T3: FIPS-197 A.1");
        load_key(KEY_FIPS, exp_fips_a1());
        idle(2);
        expect_ready(0, "busy while expanding");
        wait_done();
        idle(3);

        // T4/T5: corner-case keys
        $display("T4: all zeros");
        load_key('0, exp_zeros());
        wait_done();
        idle(3);

        $display("T5: all ones");
        load_key('1, exp_ones());
        wait_done();
        idle(3);

        // T6: reload with no gap -- must not return stale round keys
        $display("T6: back-to-back reload");
        load_key(KEY_FIPS, exp_fips_a1());
        wait_done();
        load_key('0, exp_zeros());
        wait_done();

        // T7: key_load while busy restarts the expansion; only the 2nd key
        // may produce a result.   (Confirm this is the intended spec!)
        $display("T7: key_load while busy");
        load_key('1, exp_ones(), 0);  // abandoned, no result expected
        idle(3);
        load_key(KEY_FIPS, exp_fips_a1());
        wait_done();
        idle(3);

        // T8: reset in the middle of an expansion, then recover
        $display("T8: reset mid-expansion");
        load_key('0, exp_zeros(), 0);  // abandoned by the reset
        idle(3);
        expect_ready(0, "busy before reset");
        rst_n = 0;
        idle(2);
        expect_ready(1, "idle again during reset");
        rst_n = 1;
        idle(TIMEOUT_CYC / 4);  // a stray completion would be flagged
        expect_ready(1, "still idle after reset");
        load_key(KEY_FIPS, exp_fips_a1());
        wait_done();  // DUT recovered

        idle(10);
        $display("--------------------------------------------------");
        $display("%0d keys expected, %0d round keys checked, %0d errors", keys_loaded, checked,
                 errors);
        if (errors == 0) $display("PASS");
        else $display("FAIL");
        $finish;
    end

    initial begin  // global watchdog
        #(10 * TIMEOUT_CYC * 100);
        $fatal(1, "Global watchdog expired");
    end

endmodule
