// =======================================================
//  Aserciones para el DUT
// -------------------------------------------------------
// =======================================================

`ifndef UART_SVA_SV
`define UART_SVA_SV

`timescale 1ns/1ps

// =======================================================
//  Aserciones de interfaz Wishbone
// =======================================================
module wb_sva #(    
        parameter int MAX_ACK_LAT = 8
    )(
        input logic          clk,
        input logic          rst,       
        input logic [4 : 0]  addr,
        input logic [31 : 0] data_m2dut,
        input logic          we,
        input logic [3 : 0]  sel,
        input logic          cyc,
        input logic          stb,
        input logic          ack
    );

    // Evita falsos fallos antes del primer reset
    bit rst_seen;               
    always_ff @(posedge clk) if (rst) rst_seen <= 1;


    default clocking cb @(posedge clk); endclocking
    default disable iff (rst || !rst_seen);

    wire req = cyc && stb;

    // ========================= A-WB-01 =========================
    property p_wb_stable;
        (req && !ack) |=> (!req || ($stable(addr) && $stable(data_m2dut) &&
                                    $stable(we)   && $stable(sel)));
    endproperty

    A_WB_01: assert property (p_wb_stable)
                else $error("A-WB-01: Señales inestables durante transferencia wishbone.");
    
    C_WB_01: cover  property ((req && !ack) ##1 (req && !ack) ##1 (req && ack));


    // ========================= A-WB-02 =========================
    property p_wb_ack_bounded;
        (req && !$past(req && !ack)) |-> ##[0 : MAX_ACK_LAT] ack;
    endproperty

    A_WB_02: assert property (p_wb_ack_bounded)
                else $error("A-WB-02: Señal ack no llegó en %0d ciclos.", MAX_ACK_LAT);

    C_WB_02: cover property (req ##[1 : MAX_ACK_LAT] ack);


    // ========================= A-WB-03 =========================
    A_WB_03: assert property (ack |-> $past(req))
                else $error("A-WB-03: Señal ack sin cyc/stb de previo.");


    // ========================= A-WB-04 =========================
    A_WB_04: assert property (!$isunknown(ack))
                else $error("A-WB-04: Señal ack en estado indefinido.");
endmodule : wb_sva


// =======================================================
//  Aserciones de interfaz Serial y Módem
// =======================================================
module serialMod_sva #(
        parameter int CFG_LAT = 4,
        parameter bit PAD_INV = 1
    )(
        input logic clk,
        input logic rst,

        // ----- Wishbone -----
        input logic [4 : 0]  addr,
        input logic [31 : 0] data_m2dut,
        input logic [31 : 0] data_dut2m,
        input logic          we, cyc, stb, ack,
        input logic [3 : 0]  sel,

        // ----- Serial y Módem ------
        input logic stx,     // stx_pad_o
        input logic rts,     // rts_pad_o
        input logic dtr,     // dtr_pad_o
        input logic int_o,
        input logic tx_idle
    );

    bit rst_seen;
    always_ff @(posedge clk) if (rst) rst_seen <= 1;

    default clocking cb @(posedge clk); endclocking
    default disable iff (rst || !rst_seen);

    // ----- Decodificación Wishbone de 32 bits -----
    function automatic logic [1:0] lane(input logic [3:0] s, input logic [1:0] a);
        case (s)
            4'b0001: return 2'd0;
            4'b0010: return 2'd1;
            4'b0100: return 2'd2;
            4'b1000: return 2'd3;
            default: return a;
        endcase
    endfunction

    wire [1 : 0] ln   = lane(sel, addr[1 : 0]);
    wire [2 : 0] ridx = {addr[2], ln};
    wire         dbg  = (addr[4 : 3] != 2'b00);
    wire [7 : 0] wdat = data_m2dut[8*ln +: 8];
    wire [7 : 0] rdat = data_dut2m[8*ln +: 8];

    wire acc    = cyc && stb && ack && !dbg;
    wire wr_acc = acc &&  we;
    wire rd_acc = acc && !we;

  // ----- Modelo sombra de registros -----
    logic [7 : 0]  lcr_q, dll_q, dlm_q;
    logic [4 : 0]  mcr_q;
    logic [3 : 0]  ier_q;
    wire  [15 : 0] dl   = {dlm_q, dll_q};
    wire           dlab = lcr_q[7];

    always_ff @(posedge clk) begin
        if (rst) begin
            lcr_q <= 8'h03; mcr_q <= '0; ier_q <= '0; dll_q <= '0; dlm_q <= '0;
        end else if (wr_acc) begin
            case (ridx)
                3'd0: if (dlab) dll_q <= wdat;
                3'd1: if (dlab) dlm_q <= wdat; else ier_q <= wdat[3:0];
                3'd3: lcr_q <= wdat;
                3'd4: mcr_q <= wdat[4:0];
                default: ;
            endcase
        end
    end

    wire thr_wr = wr_acc && ridx == 3'd0 && !dlab;
    wire msr_rd = rd_acc && ridx == 3'd6;

    // ----- Edad de la configuración -----
    logic [32 : 0] cfg_p;
    logic [3 : 0]  cfg_age;
    wire  [32 : 0] cfg_now = {lcr_q, mcr_q, ier_q, dl};

    always_ff @(posedge clk) begin
        cfg_p <= cfg_now;
        if (rst || cfg_now != cfg_p)  cfg_age <= '0;
        else if (cfg_age != 4'hF)     cfg_age <= cfg_age + 4'd1;
    end

    wire wr_busy = cyc && stb && we;    // Nota: !wr_busy apaga las aserciones con escritura en curso
    wire cfg_ok  = (cfg_age >= CFG_LAT) && !wr_busy && (cfg_now == cfg_p);
    wire brk     = cfg_ok && lcr_q[6] && !mcr_q[4];


    // ========================= A-SER-01 =========================
    A_SER_01_RST: assert property (disable iff (1'b0) rst |=> stx)
                    else $error("A-SER-01: Señal stx no está en 1 tras reset.");

    A_SER_01_IDLE: assert property ((tx_idle && !lcr_q[6] && cfg_ok) |-> stx)
                    else $error("A-SER-01: Señal stx en 0 sin transmitir");


    // ========================= A-SER-02 =========================
    A_SER_02: assert property ((mcr_q[4] && cfg_ok) |-> stx)
                else $error("A-SER-02: Señal stx en bajo durante modo loopback.");

    C_SER_02: cover property (mcr_q[4] && cfg_ok && !tx_idle); 


    // ========================= A-SER-03 ========================= 
    A_SER_03: assert property (brk |-> !stx)
               else $error("A-SER-03: Señal stx no está en 0 con LCR[6] = 1.");

    C_SER_03: cover property (brk && !stx);


    // ========================= A-SER-04 =========================
    logic dl0_clean;   // DL=0 y TX inactivo desde que DL pasó a 0

    always_ff @(posedge clk) begin
        if (rst)            dl0_clean <= 1'b1;
        else if (dl != 0)   dl0_clean <= 1'b0;
        else if (tx_idle)   dl0_clean <= 1'b1;
    end

    A_SER_04: assert property ((dl0_clean && cfg_ok && !lcr_q[6]) |-> stx)
                else $error("A-SER-04: Señal stx se movió con DL=0");

    C_SER_04: cover property (dl0_clean && cfg_ok && !lcr_q[6] && thr_wr);


    // ------------------------------------------------------------
    // ------------------------------------------------------------

    // ========================= A-MOD-01 =========================
    wire exp_rts = PAD_INV ? ~mcr_q[1] : mcr_q[1];
    wire exp_dtr = PAD_INV ? ~mcr_q[0] : mcr_q[0];

    A_MOD_01: assert property (cfg_ok |-> (rts == exp_rts && dtr == exp_dtr))
                else $error("A-MOD-01: Señales rts/dtr no reflejan MCR (MCR = %b, rts = %b, dtr = %b)", mcr_q, rts, dtr);


    // ========================= A-MOD-02 =========================
    wire [3 : 0] msr_exp = {mcr_q[3], mcr_q[2], mcr_q[0], mcr_q[1]};

    A_MOD_02: assert property ((msr_rd && mcr_q[4] && cfg_ok) |-> (rdat[7:4] == msr_exp))
                else $error("A-MOD-02: MSR[7:4]=%b, esperado %b", rdat[7:4], msr_exp);

    C_MOD_02a: cover property (msr_rd && mcr_q[4] && cfg_ok);
    C_MOD_02b: cover property (msr_rd && mcr_q[4] && cfg_ok && mcr_q[3:0] != 4'b0);


    // ------------------------------------------------------------
    // ------------------------------------------------------------

    // ========================= A-INT-01 =========================
    A_INT_01: assert property ((ier_q == 4'b0 && cfg_ok) |-> !int_o)
                else $error("A-INT-01: Señal int_o en 1 con IER = 0.");
    C_INT_01: cover property (int_o ##[1 : $] ((ier_q == 4'b0 && cfg_ok) && !int_o));


    // ========================= A-INT-02 =========================
    A_INT_02: assert property (!$isunknown(int_o))
                else $error("A-INT-02: Señal int_o en estado indefinido.");
endmodule : serialMod_sva

`endif //UART_SVA_SV
