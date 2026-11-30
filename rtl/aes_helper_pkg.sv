// AES-128 helper package:
//	GF(2^8) math,
//	S-boxes,
//	Round functions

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
        for (int i = 0; i < 8; i++) begin
            if (bb[0]) p ^= aa;
            aa = xtime(aa);
            bb = bb >> 1;
        end
        return p;
    endfunction

    function automatic byte_t rotl8(input byte_t b, input int n);
        return (b << n) | (b >> (8 - n));
    endfunction





endpackage

