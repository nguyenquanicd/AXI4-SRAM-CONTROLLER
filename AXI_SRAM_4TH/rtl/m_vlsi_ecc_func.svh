//--------------------------------------
//Project: AXI4 SRAM Controller
//File: m_vlsi_ecc_func.svh
//Function: Constant functions that build the Hsiao SEC-DED parity-check matrix
//          shared by m_vlsi_ecc_enc, m_vlsi_ecc_dec and the top level.
//
// Code: odd-weight-column (Hsiao) SEC-DED over N = D + A bits, where D is the
// number of data bits and A the number of word-address bits that are folded
// into the check bits but never stored ("address in ECC"):
//   - every column of H has an odd weight >= 3, the R check bits use the
//     weight-1 columns, so a single flip gives an odd-weight syndrome and a
//     double flip gives an even-weight (non-zero) syndrome;
//   - the check bits are plain XOR trees (no separate overall-parity bit), the
//     columns are taken in order of increasing weight to keep the trees short.
// A syndrome that matches an address column means "the word was read from
// (or written to) a different address than requested".
//--------------------------------------

// Number of ones in a vector
function automatic integer f_ecc_pop(input [31:0] v);
  integer i;
  begin
    f_ecc_pop = 0;
    for (i = 0; i < 32; i = i + 1) if (v[i]) f_ecc_pop = f_ecc_pop + 1;
  end
endfunction

// Smallest R such that the odd-weight columns of weight >= 3 can hold N bits.
// Number of such columns with R check bits = 2**(R-1) - R (all odd-weight values minus the R unit vectors).
function automatic integer f_ecc_r(input integer n);
  integer r;
  reg done;
  begin
    f_ecc_r = 15;
    done = 1'b0;
    for (r = 4; r < 16; r = r + 1) begin
      if (((1 << (r - 1)) - r) >= n && !done) begin
        f_ecc_r = r;
        done = 1'b1;
      end
    end
  end
endfunction

// All columns of H, 16 bits per column (column i is bits [16*i +: 16], at most 128 columns):
// the odd-weight values of weight >= 3 in order of increasing weight, then increasing value.
function automatic [2047:0] f_ecc_hall(input integer r, input integer n);
  integer w, v, cnt;
  begin
    f_ecc_hall = 2048'd0;
    cnt = 0;
    for (w = 3; w <= r; w = w + 2) begin
      for (v = 1; v < (1 << r); v = v + 1) begin
        if (f_ecc_pop(v) == w && cnt < n && cnt < 128) begin
          f_ecc_hall[16*cnt +: 16] = v[15:0];
          cnt = cnt + 1;
        end
      end
    end
  end
endfunction

// Set of syndromes that mean "single-bit error in a data bit or a check bit" (the data columns of H and the
// R unit vectors): bit v of the result is 1 when syndrome v is such a value. Used as a lookup so that the
// error class is one function of the syndrome (the OR of the per-column compares is slower).
function automatic [1023:0] f_ecc_valid(input [2047:0] h, input integer r, input integer nd);
  integer i, j;
  begin
    f_ecc_valid = 1024'd0;
    for (i = 0; i < nd; i = i + 1) f_ecc_valid[h[16*i +: 10]] = 1'b1;
    for (j = 0; j < r; j = j + 1) f_ecc_valid[1 << j] = 1'b1;
  end
endfunction

// Row j of H restricted to the first nd columns: bit i is 1 when data bit i takes part in check bit j.
function automatic [127:0] f_ecc_rowmask(input [2047:0] h, input integer j, input integer nd);
  integer i;
  begin
    f_ecc_rowmask = 128'd0;
    for (i = 0; i < nd; i = i + 1) f_ecc_rowmask[i] = h[16*i + j];
  end
endfunction

// Row j of H over the na address columns that follow the nd data columns.
function automatic [127:0] f_ecc_colmask(input [2047:0] h, input integer j, input integer nd, input integer na);
  integer i;
  begin
    f_ecc_colmask = 128'd0;
    for (i = 0; i < na; i = i + 1) f_ecc_colmask[i] = h[16*(nd + i) + j];
  end
endfunction
