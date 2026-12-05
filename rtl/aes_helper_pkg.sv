// AES-128 helper package:
//	GF(2^8) math,
//	S-boxes,
//	Transformation Functions

package aes_helper;
    typedef logic [7:0] byte_t;
    typedef logic [15:0][7:0] state_t;
    typedef logic [127:0] block_t;
    typedef byte_t sbox_t[256];

    // ---------------- GF(2^8) arithmetic (poly 0x11b) ----------------
    function automatic byte_t xtime(
        input byte_t b
    );  // multiplies by 2, check the MSB and xor with irreducable polynomial
        return {b[6:0], 1'b0} ^ (b[7] ? 8'h1b : 8'h00);
    endfunction

    function automatic byte_t gmul(input byte_t a, input byte_t b);
        byte_t p, aa, bb;
        p  = 8'h00;
        aa = a;
        bb = b;
        for (int i = 0; i < 8; i = i + 1) begin  // shift and add each instance of b[i] * a.
            if (bb[0]) p ^= aa;  // in GF(2^8), add = xor.
            aa = xtime(aa);
            bb = bb >> 1;
        end
        return p;
    endfunction

    function automatic byte_t rotl8(input byte_t b, input int n);
        return (b << n) | (b >> (8 - n));
    endfunction

    // ---------------- S-box tables, computed in GF(2^8) ----------------
    /*
     * make_sbox(): Makes the sub-box for the SubBytes step
     * The substitution box is derived from the multiplicative inverse 
     * in GF(2^8).
     *
     *
     *
     * */
    function automatic sbox_t make_sbox();
        sbox_t t;
        byte_t inv, k;
        for (int x = 0; x < 256; x++) begin
            inv = 8'h00;
            if (x != 0)
                for (int i = 1; i < 256; i++) begin
                    k = i[7:0];
                    if (gmul(x[7:0], k) == 8'h01)
                        inv = k;  // Find the multiplicative inverse in O(n^2) time
                end
            t[x] = inv ^ rotl8(inv, 1) ^ rotl8(inv, 2) ^ rotl8(inv, 3) ^ rotl8(inv, 4) ^ 8'h63;
        end
        return t;
    endfunction

    function automatic sbox_t make_inv_sbox(input sbox_t s);
        sbox_t t;
        for (int x = 0; x < 256; x++) t[s[x]] = x[7:0];
        return t;
    endfunction

    localparam sbox_t SBOX = make_sbox();
    localparam sbox_t INV_SBOX = make_inv_sbox(SBOX);

    // ---------------- Round Transformation Functions ----------------
    function automatic state_t sub_bytes(input state_t s);
        state_t r;
        for (int i = 0; i < 16; i++) r[i] = SBOX[s[i]];
        return r;
    endfunction

    function automatic state_t inv_sub_bytes(input state_t s);
        state_t r;
        for (int i = 0; i < 16; i++) r[i] = INV_SBOX[s[i]];
        return r;
    endfunction

    function automatic state_t shift_rows(input state_t s);
        state_t r;
        for (int c = 0; c < 4; c++)
        for (int row = 0; row < 4; row++) r[row+4*c] = s[row+4*((c+row)%4)];
        return r;
    endfunction

    function automatic state_t inv_shift_rows(input state_t s);
        state_t r;
        for (int c = 0; c < 4; c++)
        for (int row = 0; row < 4; row++) r[row+4*((c+row)%4)] = s[row+4*c];
        return r;
    endfunction

    function automatic state_t mix_columns(input state_t s);
        state_t r;
        byte_t a0, a1, a2, a3;

        for (int c = 0; c < 4; c++) begin
            a0 = s[4*c];
            a1 = s[4*c+1];
            a2 = s[4*c+2];
            a3 = s[4*c+3];

            r[4*c] = xtime(a0) ^ (xtime(a1) ^ a1) ^ a2 ^ a3;
            r[4*c+1] = a0 ^ xtime(a1) ^ (xtime(a2) ^ a2) ^ a3;
            r[4*c+2] = a0 ^ a1 ^ xtime(a2) ^ (xtime(a3) ^ a3);
            r[4*c+3] = (xtime(a0) ^ a0) ^ a1 ^ a2 ^ xtime(a3);
        end
        return r;
    endfunction

    function automatic state_t inv_mix_columns(input state_t s);
        state_t r;
        byte_t a0, a1, a2, a3;
        for (int c = 0; c < 4; c++) begin
            a0 = s[4*c];
            a1 = s[4*c+1];
            a2 = s[4*c+2];
            a3 = s[4*c+3];

            r[4*c] = gmul(a0, 8'h0e) ^ gmul(a1, 8'h0b) ^ gmul(a2, 8'h0d) ^ gmul(a3, 8'h09);
            r[4*c+1] = gmul(a0, 8'h09) ^ gmul(a1, 8'h0e) ^ gmul(a2, 8'h0b) ^ gmul(a3, 8'h0d);
            r[4*c+2] = gmul(a0, 8'h0d) ^ gmul(a1, 8'h09) ^ gmul(a2, 8'h0e) ^ gmul(a3, 8'h0b);
            r[4*c+3] = gmul(a0, 8'h0b) ^ gmul(a1, 8'h0d) ^ gmul(a2, 8'h09) ^ gmul(a3, 8'h0e);
        end
        return r;
    endfunction

    // ---------------- key schedule step (AES-128) ----------------
    function automatic block_t next_round_key(input block_t rk, input byte_t rcon);
        logic [31:0] w0, w1, w2, w3, t;
        w0 = rk[127:96];
        w1 = rk[95:64];
        w2 = rk[63:32];
        w3 = rk[31:0];

        // RotWord then SubWord, then Rcon on the top byte
        t  = {SBOX[w3[23:16]], SBOX[w3[15:8]], SBOX[w3[7:0]], SBOX[w3[31:24]]};
        t[31:24] ^= rcon;
        w0 ^= t;
        w1 ^= w0;
        w2 ^= w1;
        w3 ^= w2;
        return {w0, w1, w2, w3};
    endfunction

    // ---------------- block/state conversion ----------------
    function automatic state_t blk2st(input block_t b);
        state_t s;
        for (int i = 0; i < 16; i++) s[i] = b[8*(15-i)+:8];
        return s;
    endfunction

    function automatic block_t st2blk(input state_t s);
        block_t b;
        for (int i = 0; i < 16; i++) b[8*(15-i)+:8] = s[i];
        return b;
    endfunction


endpackage

