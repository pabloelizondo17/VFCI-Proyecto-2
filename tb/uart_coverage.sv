`ifndef UART_COVERAGE_SV
`define UART_COVERAGE_SV

// =======================================================
//  Recolector de cobertura funcional (uart_coverage)
// -------------------------------------------------------
//  Se conecta directo a los monitores y muestrea lo que pasa en el bus:
//    - wb_agent_ap   : configuración, accesos a registros,
//                      valores leídos de IIR, LSR, MSR y DBG2
//    - serial_rx_ap  : caracteres que el monitor RX ve en srx
//    - serial_drv_ap : desviación, separación y glitch de cada
//                      carácter (el monitor no puede medirlos)
//    - serial_tx_ap  : caracteres que salen por stx
//    - mod_agent_ap  : cambios en los pines del módem
// =======================================================

// El scoreboard declara _wb, _ser_drv, _ser_tx y _mod; este solo lo usa la cobertura
`uvm_analysis_imp_decl(_ser_rx)

class uart_coverage extends uvm_component;
    `uvm_component_utils(uart_coverage)

    // ===== Puertos =====
    uvm_analysis_imp_wb      #(wb_item,         uart_coverage) wb_imp;
    uvm_analysis_imp_ser_drv #(serial_seq_item, uart_coverage) ser_drv_imp;
    uvm_analysis_imp_ser_rx  #(serial_seq_item, uart_coverage) ser_rx_imp;
    uvm_analysis_imp_ser_tx  #(serial_seq_item, uart_coverage) ser_tx_imp;
    uvm_analysis_imp_mod     #(mod_seq_item,    uart_coverage) mod_imp;

    // ===== Configuración =====
    uart_env_cfg env_cfg;

    // ===== Copia de los registros escritos (para saber el formato y DLAB) =====
    bit [7:0]  lcr, ier, mcr;
    bit [15:0] dl;
    bit [1:0]  tl;
    bit [3:0]  pins_ant;   // {dcd, ri, dsr, cts} del último cambio
    bit [1:0]  outs_ant;   // {rts, dtr} del último cambio


    // =======================================================
    //  Covergroups
    // =======================================================

    // ----- Configuración del DUT
    covergroup cg_cfg with function sample(bit [7:0] l, bit [15:0] d, bit [1:0] t, bit [7:0] m, bit [7:0] ie);
        option.per_instance = 1;

        cp_bits: coverpoint l[1:0] { bins b5 = {0}; bins b6 = {1}; bins b7 = {2}; bins b8 = {3}; }
        cp_stop: coverpoint l[2] { bins uno = {0}; bins mas_de_uno = {1}; }
        
        // l[5:3] = {SP, EP, PE}
        cp_par:  coverpoint l[5:3] { 
          bins sin_paridad = {3'b000, 3'b010, 3'b100, 3'b110}; 
          bins impar       = {3'b001};
          bins par         = {3'b011};
          bins fija_1      = {3'b101};
          bins fija_0      = {3'b111};}

        cp_dl:   coverpoint d { 
          bins uno       = {1};
          bins rapido    = {[2:16]};
          bins medio     = {[17:64]};
          bins lento     = {[65:255]};
          bins muy_lento = {[256:65535]};}

        cp_tl:   coverpoint t { bins n1 = {0}; bins n4 = {1}; bins n8 = {2}; bins n14 = {3}; }
        cp_lb:   coverpoint m[4]   { bins normal = {0}; bins loopback = {1}; }

        // Salidas de módem pedidas por MCR, cada una en 0 y en 1
        cp_mcr_dtr:  coverpoint m[0];
        cp_mcr_rts:  coverpoint m[1];
        cp_mcr_out1: coverpoint m[2];
        cp_mcr_out2: coverpoint m[3];

        cp_ier_rda:  coverpoint ie[0];
        cp_ier_thre: coverpoint ie[1];
        cp_ier_rls:  coverpoint ie[2];
        cp_ier_ms:   coverpoint ie[3];

        x_bits_par:  cross cp_bits, cp_par;
        x_bits_stop: cross cp_bits, cp_stop;
    endgroup

    // ----- Accesos a registros: {dbg, dlab, we, dirección[2:0]} -----
    covergroup cg_regs with function sample(bit [5:0] code);
        option.per_instance = 1;

        cp_acc: coverpoint code {
          bins wr_thr  = {6'b0_0_1_000};
          bins rd_rbr  = {6'b0_0_0_000};
          bins wr_dll  = {6'b0_1_1_000};
          bins wr_dlm  = {6'b0_1_1_001};
          bins wr_ier  = {6'b0_0_1_001};
          bins rd_iir  = {6'b0_0_0_010, 6'b0_1_0_010};
          bins wr_fcr  = {6'b0_0_1_010, 6'b0_1_1_010};
          bins wr_lcr  = {6'b0_0_1_011, 6'b0_1_1_011};
          bins wr_mcr  = {6'b0_0_1_100, 6'b0_1_1_100};
          bins rd_lsr  = {6'b0_0_0_101, 6'b0_1_0_101};
          bins rd_msr  = {6'b0_0_0_110, 6'b0_1_0_110};
          bins rd_sr   = {6'b0_0_0_111, 6'b0_1_0_111};
          bins rd_dbg1 = {6'b1_0_0_000};
          bins rd_dbg2 = {6'b1_0_0_001};}
    endgroup

    // ----- Caracteres que entran por srx (monitor RX) -----
    // tipo: 0 normal, 1 paridad, 2 trama, 3 paridad y trama, 4 break
    covergroup cg_rx with function sample(int unsigned nbits, int tipo, bit [2:0] par);
        option.per_instance = 1;

        cp_bits:   coverpoint nbits { bins b5 = {5}; bins b6 = {6}; bins b7 = {7}; bins b8 = {8}; }

        cp_tipo:   coverpoint tipo { 
          bins normal = {0}; bins paridad = {1}; bins trama = {2};
          bins paridad_y_trama = {3}; bins brk = {4}; }

        // par = LCR[5:3] = {SP, EP, PE} cuando entra el carácter
        cp_par:    coverpoint par { 
          bins sin_paridad = {3'b000, 3'b010, 3'b100, 3'b110};
          bins impar       = {3'b001};
          bins par         = {3'b011};
          bins fija_1      = {3'b101};
          bins fija_0      = {3'b111}; }

        x_bits_tipo: cross cp_bits, cp_tipo;

        // Error de paridad en cada modo de paridad (sin paridad no hay bit que corromper)
        x_par_pe:    cross cp_par, cp_tipo { 
          ignore_bins sin_par = binsof(cp_par.sin_paridad);
          ignore_bins otros   = !binsof(cp_tipo.paridad); }
    endgroup

    // ----- Estímulo serial (driver): lo que el monitor RX no puede medir -----
    // tipo: igual que en cg_rx, pero según lo que se inyectó
    covergroup cg_rx_estim with function sample(int tipo, int dev, int unsigned gap, bit glitch);
        option.per_instance = 1;

        cp_tipo:   coverpoint tipo { 
          bins normal = {0}; bins paridad = {1}; bins trama = {2};
          bins paridad_y_trama = {3}; bins brk = {4}; }

        cp_dev:    coverpoint dev { 
          bins exacto       = {0};
          bins lento_ok     = {[-4:-1]};
          bins rapido_ok    = {[1:4]};
          bins lento_fuera  = {[-100:-5]};
          bins rapido_fuera = {[5:100]}; }

        cp_gap:    coverpoint gap   { bins pegado = {0}; bins corto = {[1:2]}; bins largo = {[3:$]}; }
        cp_glitch: coverpoint glitch { bins con_glitch = {1}; }

        x_tipo_gap:  cross cp_tipo, cp_gap;
    endgroup

    // ----- Caracteres que salen por stx -----
    covergroup cg_tx with function sample(int unsigned nbits, bit [2:0] par, bit sb);
        option.per_instance = 1;

        cp_bits: coverpoint nbits { bins b5 = {5}; bins b6 = {6}; bins b7 = {7}; bins b8 = {8}; }

        cp_par:  coverpoint par { 
          bins sin_paridad = {3'b000, 3'b010, 3'b100, 3'b110};
          bins impar       = {3'b001};
          bins par         = {3'b011};
          bins fija_1      = {3'b101};
          bins fija_0      = {3'b111}; }

        cp_stop: coverpoint sb    { bins uno = {0}; bins mas_de_uno = {1}; }

        x_bits_par: cross cp_bits, cp_par;
    endgroup

    // ----- Bits de LSR vistos en 1 al leerlo -----
    covergroup cg_lsr with function sample(bit [7:0] v);
        option.per_instance = 1;

        cp_dr:   coverpoint v[0] { bins uno = {1}; }
        cp_oe:   coverpoint v[1] { bins uno = {1}; }
        cp_pe:   coverpoint v[2] { bins uno = {1}; }
        cp_fe:   coverpoint v[3] { bins uno = {1}; }
        cp_bi:   coverpoint v[4] { bins uno = {1}; }
        cp_thre: coverpoint v[5] { bins uno = {1}; }
        cp_temt: coverpoint v[6] { bins uno = {1}; }
        cp_ei:   coverpoint v[7] { bins uno = {1}; }

        // Lectura de LSR con y sin error pendiente (PE, FE o BI)
        cp_err:  coverpoint (v[2] | v[3] | v[4]) { bins sin_error = {0}; bins con_error = {1}; }
    endgroup

    // ----- Tipo de interrupción visto en IIR[3:0] -----
    covergroup cg_iir with function sample(bit [3:0] id, bit [1:0] t);
        option.per_instance = 1;

        cp_id: coverpoint id { 
          bins ninguna = {4'h1};
          bins rls     = {4'h6};
          bins rda     = {4'h4};
          bins timeout = {4'hC};
          bins thre    = {4'h2};
          bins modem   = {4'h0}; }

        cp_tl: coverpoint t { bins n1 = {0}; bins n4 = {1}; bins n8 = {2}; bins n14 = {3}; }

        // RDA y timeout con cada nivel de disparo
        x_id_tl: cross cp_id, cp_tl { 
          ignore_bins otros = !binsof(cp_id.rda) && !binsof(cp_id.timeout); }
    endgroup

    // ----- Deltas de MSR vistos en 1 al leerlo -----
    covergroup cg_msr with function sample(bit [3:0] d);
        option.per_instance = 1;

        cp_dcts: coverpoint d[0] { bins uno = {1}; }
        cp_ddsr: coverpoint d[1] { bins uno = {1}; }
        cp_teri: coverpoint d[2] { bins uno = {1}; }
        cp_ddcd: coverpoint d[3] { bins uno = {1}; }
    endgroup

    // ----- Cambios en los pines del módem -----
    // cambio = {dcd, ri, dsr, cts}, out_cambio = {rts, dtr}
    covergroup cg_modem with function sample(bit [3:0] cambio, ri_edge_e ri, bit [1:0] out_cambio);
        option.per_instance = 1;

        cp_cts: coverpoint cambio[0] { bins cambia = {1}; }
        cp_dsr: coverpoint cambio[1] { bins cambia = {1}; }
        cp_dcd: coverpoint cambio[3] { bins cambia = {1}; }
        cp_ri:  coverpoint ri { bins sube = {RI_RISE}; bins baja = {RI_FALL}; }
        cp_rts: coverpoint out_cambio[1] { bins cambia = {1}; }
        cp_dtr: coverpoint out_cambio[0] { bins cambia = {1}; }
    endgroup

    // ----- Ocupación de las FIFO (lecturas de DBG2) -----
    covergroup cg_fifo with function sample(bit [4:0] rf, bit [4:0] tf);
        option.per_instance = 1;

        cp_rx: coverpoint rf { 
          bins vacia = {0}; bins uno = {1}; bins medio = {[2:13]};
          bins alto = {[14:15]}; bins llena = {16}; }

        cp_tx: coverpoint tf { 
          bins vacia = {0}; bins uno = {1}; bins medio = {[2:13]};
          bins alto = {[14:15]}; bins llena = {16}; }
    endgroup


    // ===== Constructor con la fábrica =====
    function new(string name = "uart_coverage", uvm_component parent = null);
        super.new(name, parent);

        wb_imp = new("wb_imp", this);
        ser_drv_imp = new("ser_drv_imp", this);
        ser_rx_imp = new("ser_rx_imp", this);
        ser_tx_imp = new("ser_tx_imp", this);
        mod_imp = new("mod_imp", this);

        cg_cfg = new();
        cg_regs = new();
        cg_rx = new();
        cg_rx_estim = new();
        cg_tx = new();
        cg_lsr = new();
        cg_iir = new();
        cg_msr = new();
        cg_modem = new();
        cg_fifo = new();

        reset_estado();
    endfunction

    // ===== Fase "build" de UVM =====
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db#(uart_env_cfg)::get(this, "", "env_cfg", env_cfg)) begin
            `uvm_fatal("NOCFG", "Cobertura sin objeto de configuración del ambiente (env_cfg).")
        end
    endfunction

    // ===== Valores de reset de la copia de registros =====
    function void reset_estado();
        lcr = 8'h03; ier = 0; mcr = 0; dl = 0; tl = 2'b11;
        pins_ant = 0; outs_ant = 0;
    endfunction


    // =======================================================
    //  Entradas
    // =======================================================

    // ----- Wishbone -----
    function void write_wb(wb_item t);
        bit [4:0] idx;
        bit [7:0] d;
        bit       one_hot = 1;
        bit       dlab    = lcr[7];

        if (t.kind == WB_RESET) begin
            if (t.data[0]) reset_estado();
            return;
        end

        case (t.sel)
            4'b0001: begin idx = {t.addr[4:2], 2'd0}; d = t.data[7:0];   end
            4'b0010: begin idx = {t.addr[4:2], 2'd1}; d = t.data[15:8];  end
            4'b0100: begin idx = {t.addr[4:2], 2'd2}; d = t.data[23:16]; end
            4'b1000: begin idx = {t.addr[4:2], 2'd3}; d = t.data[31:24]; end
            default: begin idx = {t.addr[4:2], 2'd0}; d = t.data[7:0]; one_hot = 0; end
        endcase

        // ----- Registros de depuración (lectura de 32 bits) -----
        if (t.sel == 4'b1111 && !t.we) begin
            if (idx == 8)  cg_regs.sample(6'b1_0_0_000);
            if (idx == 12) begin
                cg_regs.sample(6'b1_0_0_001);
                cg_fifo.sample(t.data[16:12], t.data[7:3]);   // rf_count, tf_count
            end
            return;
        end

        if (!one_hot || idx >= 8) return;

        cg_regs.sample({1'b0, dlab, t.we, idx[2:0]});

        if (t.we) begin
            case (idx[2:0])
                3'd0: if (dlab) dl[7:0] = d;
                3'd1: if (dlab) dl[15:8] = d;
                      else begin
                          ier = d;
                          cg_cfg.sample(lcr, dl, tl, mcr, ier);   // IER es lo último de config_DUT
                      end
                3'd2: tl  = d[7:6];
                3'd3: lcr = d;
                3'd4: mcr = d;
                default: ;
            endcase
        end
        else begin
            case (idx[2:0])
                3'd2: cg_iir.sample(d[3:0], tl);
                3'd5: cg_lsr.sample(d);
                3'd6: cg_msr.sample(d[3:0]);
                default: ;
            endcase
        end
    endfunction

    // ----- Carácter que el monitor RX vio en srx -----
    function void write_ser_rx(serial_seq_item t);
        int tipo;
        bit pe_err;

        if (mcr[4] || dl == 0) return;        // en loopback o con DL = 0 el DUT no recibe srx

        // Paridad recibida contra la que corresponde al dato (solo si hay paridad)
        pe_err = lcr[3] && (t.parity_bit != env_cfg.serial_cfg.parity_of(t.data, t.data_bits, lcr[4], lcr[5]));

        if (t.break_visto) tipo = 4;
        else               tipo = (!t.stop_bit_ok ? 2 : 0) + (pe_err ? 1 : 0);

        cg_rx.sample(t.data_bits, tipo, lcr[5:3]);
    endfunction

    // ----- Carácter que manda el driver por srx (solo lo que el monitor no mide) -----
    function void write_ser_drv(serial_seq_item t);
        int tipo;
        bit pe_ef = t.parity_err && lcr[3];   // sin paridad el error de paridad no existe

        if (mcr[4] || dl == 0) return;        // en loopback o con DL = 0 el DUT no recibe srx

        if (t.is_break) tipo = 4;
        else            tipo = (t.frame_err ? 2 : 0) + (pe_ef ? 1 : 0);

        cg_rx_estim.sample(tipo, t.baud_dev_pct, t.gap, t.glitch != GLITCH_NONE);
    endfunction

    // ----- Carácter que sale por stx -----
    function void write_ser_tx(serial_seq_item t);
        if (t.break_visto) return;
        cg_tx.sample(t.data_bits, lcr[5:3], lcr[2]);
    endfunction

    // ----- Cambio en los pines del módem -----
    function void write_mod(mod_seq_item t);
        bit [3:0] p = {t.dcd_pad_i, t.ri_pad_i, t.dsr_pad_i, t.cts_pad_i};
        bit [1:0] o = {t.rts_pad_o, t.dtr_pad_o};

        cg_modem.sample(p ^ pins_ant, t.ri_edge, o ^ outs_ant);
        pins_ant = p;
        outs_ant = o;
    endfunction


    // =======================================================
    //  Reporte
    // =======================================================

    // ===== Cobertura total: promedio de los covergroups =====
    function real total();
        return (cg_cfg.get_inst_coverage()  + cg_regs.get_inst_coverage() +
                cg_rx.get_inst_coverage()   + cg_rx_estim.get_inst_coverage() +
                cg_tx.get_inst_coverage()   +
                cg_lsr.get_inst_coverage()  + cg_iir.get_inst_coverage()  +
                cg_msr.get_inst_coverage()  + cg_modem.get_inst_coverage() +
                cg_fifo.get_inst_coverage()) / 10.0;
    endfunction

    // ===== Fase "report" de UVM =====
    function void report_phase(uvm_phase phase);
        `uvm_info("COV", $sformatf({"\nCobertura funcional de esta corrida",
                  "\n  cg_cfg      %6.2f %%\n  cg_regs     %6.2f %%\n  cg_rx       %6.2f %%",
                  "\n  cg_rx_estim %6.2f %%",
                  "\n  cg_tx       %6.2f %%\n  cg_lsr      %6.2f %%\n  cg_iir      %6.2f %%",
                  "\n  cg_msr      %6.2f %%\n  cg_modem    %6.2f %%\n  cg_fifo     %6.2f %%",
                  "\n  TOTAL       %6.2f %%"},
                  cg_cfg.get_inst_coverage(),  cg_regs.get_inst_coverage(),
                  cg_rx.get_inst_coverage(),   cg_rx_estim.get_inst_coverage(),
                  cg_tx.get_inst_coverage(),
                  cg_lsr.get_inst_coverage(),  cg_iir.get_inst_coverage(),
                  cg_msr.get_inst_coverage(),  cg_modem.get_inst_coverage(),
                  cg_fifo.get_inst_coverage(), total()), UVM_NONE)
    endfunction
endclass : uart_coverage

`endif //UART_COVERAGE_SV