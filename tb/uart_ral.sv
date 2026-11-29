// =======================================================
//  Infraestructura RAL
// -------------------------------------------------------
// Modelo RAL (registros | dirección | modo (W y/o R)):
//      - RBR | 0 | R
//      - THR | 0 | W
//      - IER | 1 | RW
//      - IIR | 2 | R
//      - FCR | 2 | W
//      - LCR | 3 | RW
//      - MCR | 4 | W
//      - LSR | 5 | R
//      - MSR | 6 | R
//      - SR  | 7 | RW
//
//      - DL1 | 0 | RW
//      - DL2 | 1 | RW
//
//      - DBG1 | 8  | R
//      - DBG2 | 12 | R
// =======================================================


`ifndef UART_RAL_SV
`define UART_RAL_SV

// =======================================================
// Modelo RAL
// =======================================================

// ===== Registro RBR ====================================
class uart_rbr_reg extends uvm_reg;
    `uvm_object_utils(uart_rbr_reg)

    rand uvm_reg_field rx;

    // ===== Constructor con la fábrica =====
    function new(string name = "rbr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        rx = uvm_reg_field::type_id::create("rx");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        rx.configure(this, 8, 0, "RO", 1, 8'b0, 0, 0, 0);
    endfunction
endclass : uart_rbr_reg


// ===== Registro THR ====================================
class uart_thr_reg extends uvm_reg;
    `uvm_object_utils(uart_thr_reg)

    rand uvm_reg_field tx;

    // ===== Constructor con la fábrica =====
    function new(string name = "thr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        tx = uvm_reg_field::type_id::create("tx");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        tx.configure(this, 8, 0, "WO", 0, 8'b0, 0, 1, 0);
    endfunction
endclass : uart_thr_reg


// ===== Registro IER ====================================
class uart_ier_reg extends uvm_reg;
    `uvm_object_utils(uart_ier_reg)

    rand uvm_reg_field rda, thre, rls, ms;

    // ===== Constructor con la fábrica =====
    function new(string name = "ier"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        rda  = uvm_reg_field::type_id::create("rda");
        thre = uvm_reg_field::type_id::create("thre");
        rls  = uvm_reg_field::type_id::create("rls");
        ms   = uvm_reg_field::type_id::create("ms");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        rda .configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 0);
        thre.configure(this, 1, 1, "RW", 0, 1'b0, 1, 1, 0);
        rls .configure(this, 1, 2, "RW", 0, 1'b0, 1, 1, 0);
        ms  .configure(this, 1, 3, "RW", 0, 1'b0, 1, 1, 0);
    endfunction
endclass : uart_ier_reg


// ===== Registro IIR ====================================
class uart_iir_reg extends uvm_reg;
    `uvm_object_utils(uart_iir_reg)

    rand uvm_reg_field ip, ii, fifoen;

    // ===== Constructor con la fábrica =====
    function new(string name = "iir"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        ip     = uvm_reg_field::type_id::create("ip");
        ii     = uvm_reg_field::type_id::create("ii");
        fifoen = uvm_reg_field::type_id::create("fifoen");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        ip    .configure(this, 1, 0, "RO", 1, 1'b1,   1, 0, 0);
        ii    .configure(this, 3, 1, "RO", 1, 3'b000, 1, 0, 0);
        fifoen.configure(this, 2, 6, "RO", 0, 2'b11,  1, 0, 0);
    endfunction
endclass : uart_iir_reg


// ===== Registro FCR ====================================
class uart_fcr_reg extends uvm_reg;
    `uvm_object_utils(uart_fcr_reg)

    rand uvm_reg_field rfr, tfr, tl;

    // ===== Constructor con la fábrica =====
    function new(string name = "fcr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        rfr = uvm_reg_field::type_id::create("rfr");
        tfr = uvm_reg_field::type_id::create("tfr");
        tl  = uvm_reg_field::type_id::create("tl");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        rfr.configure(this, 1, 1, "WO", 0, 1'b0,  1, 1, 0);
        tfr.configure(this, 1, 2, "WO", 0, 1'b0,  1, 1, 0);
        tl .configure(this, 2, 6, "WO", 0, 2'b11, 1, 1, 0);
    endfunction
endclass : uart_fcr_reg


// ===== Registro LCR ====================================
class uart_lcr_reg extends uvm_reg;
    `uvm_object_utils(uart_lcr_reg)

    rand uvm_reg_field bits, sb, pe, ep, sp, bc, dl;

    // ===== Constructor con la fábrica =====
    function new(string name = "lcr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        bits = uvm_reg_field::type_id::create("bits");
        sb   = uvm_reg_field::type_id::create("sb");
        pe   = uvm_reg_field::type_id::create("pe");
        ep   = uvm_reg_field::type_id::create("ep");
        sp   = uvm_reg_field::type_id::create("sp");
        bc   = uvm_reg_field::type_id::create("bc");
        dl   = uvm_reg_field::type_id::create("dl");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        bits.configure(this, 2, 0, "RW", 0, 2'b11, 1, 1, 0);
        sb  .configure(this, 1, 2, "RW", 0, 1'b0,  1, 1, 0);
        pe  .configure(this, 1, 3, "RW", 0, 1'b0,  1, 1, 0);
        ep  .configure(this, 1, 4, "RW", 0, 1'b0,  1, 1, 0);
        sp  .configure(this, 1, 5, "RW", 0, 1'b0,  1, 1, 0);
        bc  .configure(this, 1, 6, "RW", 0, 1'b0,  1, 1, 0);
        dl  .configure(this, 1, 7, "RW", 0, 1'b0,  1, 1, 0); // <= DLAB
    endfunction
endclass : uart_lcr_reg


// ===== Registro MCR ====================================
class uart_mcr_reg extends uvm_reg;
    `uvm_object_utils(uart_mcr_reg)

    rand uvm_reg_field dtr, rts, out1, out2, lb;

    // ===== Constructor con la fábrica =====
    function new(string name = "mcr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        dtr  = uvm_reg_field::type_id::create("dtr");
        rts  = uvm_reg_field::type_id::create("rts");
        out1 = uvm_reg_field::type_id::create("out1");
        out2 = uvm_reg_field::type_id::create("out2");
        lb   = uvm_reg_field::type_id::create("lb");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        dtr .configure(this, 1, 0, "WO", 0, 1'b0,  1, 1, 0);
        rts .configure(this, 1, 1, "WO", 0, 1'b0,  1, 1, 0);
        out1.configure(this, 1, 2, "WO", 0, 1'b0,  1, 1, 0);
        out2.configure(this, 1, 3, "WO", 0, 1'b0,  1, 1, 0);
        lb  .configure(this, 1, 4, "WO", 0, 1'b0,  1, 1, 0);
    endfunction
endclass : uart_mcr_reg


// ===== Registro LSR ====================================
class uart_lsr_reg extends uvm_reg;
    `uvm_object_utils(uart_lsr_reg)

    rand uvm_reg_field dr, oe, pe, fe, bi, tfe, te, ei;

    // ===== Constructor con la fábrica =====
    function new(string name = "lsr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        dr  = uvm_reg_field::type_id::create("dr");
        oe  = uvm_reg_field::type_id::create("oe");
        pe  = uvm_reg_field::type_id::create("pe");
        fe  = uvm_reg_field::type_id::create("fe");
        bi  = uvm_reg_field::type_id::create("bi");
        tfe = uvm_reg_field::type_id::create("tfe");
        te  = uvm_reg_field::type_id::create("te");
        ei  = uvm_reg_field::type_id::create("ei");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        dr  .configure(this, 1, 0, "RO", 1, 1'b0,  1, 0, 0);
        oe  .configure(this, 1, 1, "RO", 1, 1'b0,  1, 0, 0);
        pe  .configure(this, 1, 2, "RO", 1, 1'b0,  1, 0, 0);
        fe  .configure(this, 1, 3, "RO", 1, 1'b0,  1, 0, 0);
        bi  .configure(this, 1, 4, "RO", 1, 1'b0,  1, 0, 0);
        tfe .configure(this, 1, 5, "RO", 1, 1'b1,  1, 0, 0);
        te  .configure(this, 1, 6, "RO", 1, 1'b1,  1, 0, 0);
        ei  .configure(this, 1, 7, "RO", 1, 1'b0,  1, 0, 0);
    endfunction
endclass : uart_lsr_reg


// ===== Registro MSR ====================================
class uart_msr_reg extends uvm_reg;
    `uvm_object_utils(uart_msr_reg)

    rand uvm_reg_field dcts, ddsr, teri, ddcd, ccts, cdsr, cri, cdcd;

    // ===== Constructor con la fábrica =====
    function new(string name = "msr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        dcts = uvm_reg_field::type_id::create("dcts");
        ddsr = uvm_reg_field::type_id::create("ddsr");
        teri = uvm_reg_field::type_id::create("teri");
        ddcd = uvm_reg_field::type_id::create("ddcd");
        ccts = uvm_reg_field::type_id::create("ccts");
        cdsr = uvm_reg_field::type_id::create("cdsr");
        cri  = uvm_reg_field::type_id::create("cri");
        cdcd = uvm_reg_field::type_id::create("cdcd");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        dcts.configure(this, 1, 0, "RC", 1, 1'b0,  1, 0, 0);
        ddsr.configure(this, 1, 1, "RC", 1, 1'b0,  1, 0, 0);
        teri.configure(this, 1, 2, "RC", 1, 1'b0,  1, 0, 0);
        ddcd.configure(this, 1, 3, "RC", 1, 1'b0,  1, 0, 0);
        ccts.configure(this, 1, 4, "RO", 1, 1'b0,  0, 0, 0);
        cdsr.configure(this, 1, 5, "RO", 1, 1'b0,  0, 0, 0);
        cri .configure(this, 1, 6, "RO", 1, 1'b0,  0, 0, 0);
        cdcd.configure(this, 1, 7, "RO", 1, 1'b0,  0, 0, 0);
    endfunction
endclass : uart_msr_reg


// ===== Registro SR =====================================
class uart_sr_reg extends uvm_reg;
    `uvm_object_utils(uart_sr_reg)

    rand uvm_reg_field scratch;

    // ===== Constructor con la fábrica =====
    function new(string name = "sr"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        scratch = uvm_reg_field::type_id::create("scratch");
    
        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        scratch.configure(this, 8, 0, "RW", 0, 8'b0, 1, 1, 0);
    endfunction
endclass : uart_sr_reg


// ===== Registro DL1 ====================================
class uart_dl1_reg extends uvm_reg;
    `uvm_object_utils(uart_dl1_reg)

    rand uvm_reg_field dl1;

    // ===== Constructor con la fábrica =====
    function new(string name = "dl1"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        dl1 = uvm_reg_field::type_id::create("dl1");
    
        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        dl1.configure(this, 8, 0, "RW", 0, 8'b0, 1, 1, 0);
    endfunction
endclass : uart_dl1_reg

// ===== Registro DL2 ====================================
class uart_dl2_reg extends uvm_reg;
    `uvm_object_utils(uart_dl2_reg)

    rand uvm_reg_field dl2;

    // ===== Constructor con la fábrica =====
    function new(string name = "dl2"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 8, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        dl2 = uvm_reg_field::type_id::create("dl2");
    
        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        dl2.configure(this, 8, 0, "RW", 0, 8'b0, 1, 1, 0);
    endfunction
endclass : uart_dl2_reg


// ===== Registro DBG1 ===================================
class uart_dbg1_reg extends uvm_reg;
    `uvm_object_utils(uart_dbg1_reg)

    rand uvm_reg_field lsr_v, ier_v, iir_v, lcr_v, msr_v;

    // ===== Constructor con la fábrica =====
    function new(string name = "dbg1"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 32, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        lsr_v = uvm_reg_field::type_id::create("lsr_v");
        ier_v = uvm_reg_field::type_id::create("ier_v");
        iir_v = uvm_reg_field::type_id::create("iir_v");
        lcr_v = uvm_reg_field::type_id::create("lcr_v");
        msr_v = uvm_reg_field::type_id::create("msr_v");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        lsr_v.configure(this, 8, 0,  "RO", 1, 8'h60, 1, 0, 0);
        ier_v.configure(this, 4, 8,  "RO", 1, 4'h0,  1, 0, 0);
        iir_v.configure(this, 4, 12, "RO", 1, 4'h1,  1, 0, 0);
        lcr_v.configure(this, 8, 16, "RO", 1, 8'h03, 1, 0, 0);
        msr_v.configure(this, 8, 24, "RO", 1, 8'h00, 0, 0, 0);
    endfunction
endclass : uart_dbg1_reg


// ===== Registro DBG2 ===================================
class uart_dbg2_reg extends uvm_reg;
    `uvm_object_utils(uart_dbg2_reg)

    rand uvm_reg_field tstate, tf_count, rstate, rf_count, mcr_v, fcr_v;

    // ===== Constructor con la fábrica =====
    function new(string name = "dbg2"); 
        //(nombre, total_bits, cobertura)
        super.new(name, 32, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        tstate   = uvm_reg_field::type_id::create("tstate");
        tf_count = uvm_reg_field::type_id::create("tf_count");
        rstate   = uvm_reg_field::type_id::create("rstate");
        rf_count = uvm_reg_field::type_id::create("rf_count");
        mcr_v    = uvm_reg_field::type_id::create("mcr_v");
        fcr_v    = uvm_reg_field::type_id::create("fcr_v");

        //(padre, tamaño, pos. de lsb, acceso, volatil, 
        // valor rst, rst conocido, rand? y se accede solo)
        tstate  .configure(this, 3, 0,  "RO", 1, 3'h0,  1, 0, 0);
        tf_count.configure(this, 5, 3,  "RO", 1, 5'h00, 1, 0, 0);
        rstate  .configure(this, 4, 8,  "RO", 1, 4'h0,  1, 0, 0);
        rf_count.configure(this, 5, 12, "RO", 1, 5'h00, 1, 0, 0);
        mcr_v   .configure(this, 5, 17, "RO", 1, 5'h00, 1, 0, 0);
        fcr_v   .configure(this, 2, 22, "RO", 1, 2'h3,  1, 0, 0);
    endfunction
endclass : uart_dbg2_reg


// ===== Bloque de registros =============================
class uart_reg_block extends uvm_reg_block;
    `uvm_object_utils(uart_reg_block)

    uvm_reg_map map_dlab0;
    uvm_reg_map map_dlab1;

    rand uart_rbr_reg  rbr;
    rand uart_thr_reg  thr;
    rand uart_ier_reg  ier;
    rand uart_iir_reg  iir;
    rand uart_fcr_reg  fcr;
    rand uart_lcr_reg  lcr;
    rand uart_mcr_reg  mcr;
    rand uart_lsr_reg  lsr;
    rand uart_msr_reg  msr;
    rand uart_sr_reg   sr;
    rand uart_dl1_reg  dl1;
    rand uart_dl2_reg  dl2;
    rand uart_dbg1_reg dbg1;
    rand uart_dbg2_reg dbg2;

    // ===== Constructor con la fábrica =====
    function new(string name = "uart_reg_block"); 
        super.new(name, UVM_NO_COVERAGE); 
    endfunction

    virtual function void build();
        rbr  = uart_rbr_reg::type_id::create("rbr");
        thr  = uart_thr_reg::type_id::create("thr");
        ier  = uart_ier_reg::type_id::create("ier");
        iir  = uart_iir_reg::type_id::create("iir");
        fcr  = uart_fcr_reg::type_id::create("fcr");
        lcr  = uart_lcr_reg::type_id::create("lcr");
        mcr  = uart_mcr_reg::type_id::create("mcr");
        lsr  = uart_lsr_reg::type_id::create("lsr");
        msr  = uart_msr_reg::type_id::create("msr");
        sr   = uart_sr_reg::type_id::create("sr");
        dl1  = uart_dl1_reg::type_id::create("dl1");
        dl2  = uart_dl2_reg::type_id::create("dl2");
        dbg1 = uart_dbg1_reg::type_id::create("dbg1");
        dbg2 = uart_dbg2_reg::type_id::create("dbg2");

        rbr.configure(this); rbr.build();
        thr.configure(this); thr.build();
        ier.configure(this); ier.build();
        iir.configure(this); iir.build();
        fcr.configure(this); fcr.build();
        lcr.configure(this); lcr.build();
        mcr.configure(this); mcr.build();
        lsr.configure(this); lsr.build();
        msr.configure(this); msr.build();
        sr.configure(this); sr.build();
        dl1.configure(this); dl1.build();
        dl2.configure(this); dl2.build();
        dbg1.configure(this); dbg1.build();
        dbg2.configure(this); dbg2.build();

        // ===== Mapa 1: map_dlab0 (RBR, THR, IER, IIR,
        //       FCR, LCR, MCR, LSR, MSR, SR, DBG1, DBG2) =====
        //            (name, base_addr, n_bytes, endian, byte_addressing = 1)
        map_dlab0 = create_map("map_dlab0", 'h0, 4, UVM_LITTLE_ENDIAN, 1);

        map_dlab0.add_reg(rbr, 'h0, "RO");
        map_dlab0.add_reg(thr, 'h0, "WO");
        map_dlab0.add_reg(ier, 'h1, "RW");
        map_dlab0.add_reg(iir, 'h2, "RO");
        map_dlab0.add_reg(fcr, 'h2, "WO");
        map_dlab0.add_reg(lcr, 'h3, "RW");
        map_dlab0.add_reg(mcr, 'h4, "WO");
        map_dlab0.add_reg(lsr, 'h5, "RO");
        map_dlab0.add_reg(msr, 'h6, "RO");
        map_dlab0.add_reg(sr,  'h7, "RW");
        map_dlab0.add_reg(dbg1,'h8, "RO");
        map_dlab0.add_reg(dbg2,'hC, "RO");


        // ===== Mapa 2: map_dlab1 (DL1, DL2, IIR, FCR, 
        //       LCR, MCR, LSR, MSR, SR, DBG1, DBG2) =====
        map_dlab1 = create_map("map_dlab1", 'h0, 4, UVM_LITTLE_ENDIAN, 1);

        map_dlab1.add_reg(dl1, 'h0, "RW");
        map_dlab1.add_reg(dl2, 'h1, "RW");
        map_dlab1.add_reg(iir, 'h2, "RO");
        map_dlab1.add_reg(fcr, 'h2, "WO");
        map_dlab1.add_reg(lcr, 'h3, "RW");
        map_dlab1.add_reg(mcr, 'h4, "WO");
        map_dlab1.add_reg(lsr, 'h5, "RO");
        map_dlab1.add_reg(msr, 'h6, "RO");
        map_dlab1.add_reg(sr,  'h7, "RW");
        map_dlab1.add_reg(dbg1,'h8, "RO");
        map_dlab1.add_reg(dbg2,'hC, "RO");

        default_map = map_dlab0;

        // ===== Accesos por backdoor =====
      	dbg2.add_hdl_path_slice("tf_count", 3,  5, 1);
		dbg2.add_hdl_path_slice("rf_count", 12, 5);

        lock_model();
    endfunction
endclass : uart_reg_block


// =======================================================
// Adaptador RAL
//  -reg2bus: traduce operaciones del registro al bus
//  -bus2reg: traduce operaciones del bus al registro
// =======================================================
class uart_reg_adapter extends uvm_reg_adapter;
    `uvm_object_utils(uart_reg_adapter)
    wb_agent_cfg cfg;

    // ===== Constructor con la fábrica =====
    function new(string name = "uart_reg_adapter");
        super.new(name);

        supports_byte_enable = 0;
        provides_responses   = 0;
    endfunction

    // ===== Escritura del modelo al bus =====
    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
        wb_item      item      = wb_item::type_id::create("item");
        int unsigned lane      = rw.addr[1 : 0];     // byte donde "vive" el registro dentro de la palabra data
        bit          full_word = (rw.n_bits == 32);  // n_bits: size del registro segun el mapa

        item.kind = WB_BUS;
        item.we   = (rw.kind == UVM_WRITE);
        item.addr = rw.addr;
        item.data = (rw.kind != UVM_WRITE) ? '0 : 
                    full_word              ? rw.data[31:0]
                                           : ((rw.data & 64'hFF) << (8*lane));
        item.sel  = full_word ? 4'b1111 : (4'b0001 << lane);

        // ===== Aleatorización de delay y rst_cycles =====
        if (cfg == null) begin
            `uvm_fatal("ADAPTER", "El adaptador no tiene wb_agent_cfg asignado.")
        end else begin
            item.delay_min      = cfg.delay_min;
            item.delay_max      = cfg.delay_max;

            if(!item.randomize(delay, rst_cycles)) begin    
                // Nota: (kind = WB_BUS -> rst_cycles = 0)
                `uvm_fatal("ADAPTER", "Proceso .randomize() del item falló.")
            end
        end

        return item;
    endfunction

    // ===== Escritura del bus al modelo =====
    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
        wb_item      item;
        int unsigned lane;

        // ===== Verificación de seguridad =====
        if (!$cast(item, bus_item)) begin
            `uvm_fatal("ADAPTER", "bus2reg recibió un ítem que no es de tipo wb_item")
            return;
        end

        case(item.sel)
            4'b0010: lane = 1;
            4'b0100: lane = 2;
            4'b1000: lane = 3;
            default: lane = 0;
        endcase

        rw.kind   = item.we ? UVM_WRITE : UVM_READ;
        rw.addr   = item.addr;
        rw.data   = (item.sel == 4'b1111) ? item.data : ((item.data >> (8*lane)) & 32'hFF);
        rw.status = UVM_IS_OK;
    endfunction
endclass : uart_reg_adapter

// =======================================================
// Puente RAL (wb_ral_bridge)
//  - Envía cada transacción al predictor del mapa correcto
// =======================================================
class wb_ral_bridge extends uvm_subscriber #(wb_item);
    `uvm_component_utils(wb_ral_bridge)

    uart_reg_block               ral;
    uvm_analysis_port #(wb_item) ap_dlab0, ap_dlab1;
    bit                          dlab;   // refleja LCR[7] del DUT (0 tras reset)

    // ===== Constructor con la fábrica =====
    function new(string name = "wb_ral_bridge", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ===== Fase "build" de UVM =====
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        ap_dlab0 = new("ap_dlab0", this);
        ap_dlab1 = new("ap_dlab1", this);
    endfunction

    // ===== Transacción del monitor Wishbone =====
    function void write(wb_item t);
        case (t.kind)
            // ----- Reset (activo en alto): espejo y DLAB a su valor de reset -----
            WB_RESET: if (t.data[0]) begin
                ral.reset();
                dlab = 1'b0;
            end

            WB_BUS: begin
                // ----- Se enruta con el DLAB vigente ANTES de este acceso -----
                if (dlab) ap_dlab1.write(t);
                else      ap_dlab0.write(t);

                // ----- Escritura al carril 3 de la dirección 3: LCR[7:0] = data[31:24] -----
                if (t.we && t.addr == 'h3 && t.sel == 4'b1000)
                    dlab = t.data[31];
            end
        endcase
    endfunction
endclass : wb_ral_bridge

`endif //UART_RAL_SV
