`ifndef UART_SCOREBOARD_SV
`define UART_SCOREBOARD_SV

// =======================================================
//  Scoreboard (uart_scoreboard)
// -------------------------------------------------------
//  Compara lo que hace el DUT con lo que dice la especificación del core. Si la especificación no dice nada sobre algo 
//  se anota como ambigüedad.
//  Cuando se lee algo del DUT pueden pasar tres cosas:
//    1. Coincide con la especificación: todo bien.
//    2. Coincide con un bug que ya se conoce del RTL: sale DUT_BUG_D... Es error,
//       a menos que dicho defecto esté en +UART_SCB_KNOWN (ahí sale como warning).
//    3. No coincide con nada: sale CHECK_<REG>.
//  Bugs conocidos: D01 rts/dtr, D02 MSR[7:4], D03 TERI, D05 deltas en loopback,
//  D06 FIFO RX vacía, D08 PE/FE/BI. En D03, D05, D06 y D08 el modelo se ajusta
//  para que el bug no provoque errores en cadena en otros chequeos.
// =======================================================

`uvm_analysis_imp_decl(_wb)
`uvm_analysis_imp_decl(_ser_drv)
`uvm_analysis_imp_decl(_ser_tx)
`uvm_analysis_imp_decl(_mod)

class uart_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(uart_scoreboard)

  //Puertos
  uvm_analysis_imp_wb      #(wb_item,         uart_scoreboard) wb_imp;
  uvm_analysis_imp_ser_drv #(serial_seq_item, uart_scoreboard) serial_drv_imp;
  uvm_analysis_imp_ser_tx  #(serial_seq_item, uart_scoreboard) serial_tx_imp;
  uvm_analysis_imp_mod     #(mod_seq_item,    uart_scoreboard) mod_imp;

  //Configuración
  uart_env_cfg   env_cfg;
  virtual wb_if  vif;
  virtual mod_if mod_vif;

  // Carácter recibido. pop_vacio = se leyó RBR justo cuando estaba llegando (ver D06)
  typedef struct { bit [7:0] data; bit pe, fe, bi, compare, recibido, pop_vacio; longint unsigned t_pub; } rx_entry_t;
  typedef struct { bit [7:0] data; bit compare; } tx_entry_t;
  typedef enum {EST_NO, EST_SI, EST_DUDA} estado_e;
  typedef struct { int unsigned n; longint unsigned t; string desc; } bug_info_t;

  //Registros del modelo
  bit [7:0]  lcr, ier, mcr, scratch;
  bit [15:0] dl;
  bit [1:0]  fcr_tl;
  bit        in_reset;

  //Colas
  tx_entry_t exp_tx[$]; //escrito en THR que no ha salido por stx
  rx_entry_t rx_q[$];   //recibido por srx que no se ha leído
  bit [7:0]  lb_q[$];   //loopback: escrito en THR que no se ha leído

  //Tiempos y estado general
  longint unsigned t_actual, last_tx_t, lsr_oe_t, t_pop; //t_pop: cuándo se sacó el último dato de la FIFO RX
  bit lsr_oe;      //hubo un overrun que todavía no se leyó en LSR
  bit thre_leido;  //ya se limpió la interrupción de THRE

  //LSR {EI, BI, FE, PE}. Llevamos también lo que haría el RTL en PE/FE/BI porque afecta a IIR (D08)
  bit [2:0] esp_st;  //PE/FE/BI que debería mostrar LSR según la especificación
  bit       esp_ei, ei_nv; //EI: se activa cuando entra un error a la FIFO y se borra al leer LSR
  bit       top_rev; //el carácter de arriba ya mostró sus errores
  bit [2:0] rtl_st;  //PE/FE/BI según el RTL (solo suben por flanco, D08)
  bit [2:0] rtl_nv;  //valor anterior, para detectar el flanco
  bit [3:0] lsr_dd;  //bits que no podemos saber con seguridad

  //MSR {DCD, RI, DSR, CTS}
  bit [3:0] msr_pins;            //valor de los pines
  bit [3:0] d_esp, d_rtl;        //deltas según la especificación y según el RTL (D03/D05)
  bit [3:0] d_lb, d_dd;          //diferencias que vienen del loopback; deltas que no sabemos
  bit [3:0] ult_de, ult_dr;      //deltas del último cambio
  longint unsigned msr_chg_t, msr_rd_t;

  //Salidas rts/dtr
  bit [1:0] out_obs;
  bit out_valido, out_chk;
  longint unsigned out_obs_t, mcr_wr_t;

  //Reporte
  bug_info_t   bugs[string];
  bit          excluido[string];
  int unsigned max_print = 3;
  int unsigned n_comparaciones, n_resoluciones;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    wb_imp         = new("wb_imp", this);
    serial_drv_imp = new("serial_drv_imp", this);
    serial_tx_imp  = new("serial_tx_imp", this);
    mod_imp        = new("mod_imp", this);
  endfunction

  function void build_phase(uvm_phase phase);
    string tok = "";
    super.build_phase(phase);
    if (!uvm_config_db#(uart_env_cfg)::get(this, "", "env_cfg", env_cfg))
      `uvm_fatal("NOCFG", "El scoreboard no encontró el env_cfg en el config_db")
    vif       = env_cfg.wb_cfg.wb_vif;
    mod_vif   = env_cfg.mod_cfg.vif;
    max_print = env_cfg.scb_max_print;
    //Se separa la lista de bugs excluidos, por ejemplo "D01,D02"
    for (int i = 0; i <= env_cfg.scb_known.len(); i++)
      if (i == env_cfg.scb_known.len() || env_cfg.scb_known[i] == 8'h2C) begin
        if (tok.len() > 0) excluido[tok] = 1;
        tok = "";
      end
      else tok = {tok, env_cfg.scb_known.substr(i, i)};
    reset_model();
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge vif.rst);
      in_reset = 1;
      reset_model();
      @(negedge vif.rst);
      in_reset = 0;
      repeat (3) @(posedge vif.clk);
      if (!out_valido) begin //se guarda el valor de rts/dtr después del reset
        out_obs    = {mod_vif.rts_pad_o, mod_vif.dtr_pad_o};
        out_obs_t  = vif.clk_counter;
        out_valido = 1;
      end
    end
  endtask

  //==================================Entradas==================================

  // Se calcula la dirección interna igual que uart_wb.v (con LITLE_ENDIAN): {addr[4:2], carril}.
  // Si sel no tiene un solo bit en 1, el carril es 0
  function void write_wb(wb_item item);
    bit [4:0] idx;
    bit [7:0] dato;
    bit one_hot = 1;

    if (item.kind == WB_RESET || in_reset) return;
    t_actual = item.stamp;
    actualizar_recibidos();
    actualizar_lsr();
    check_mod_out();

    case (item.sel)
      4'b0001: begin idx = {item.addr[4:2], 2'd0}; dato = item.data[7:0];   end
      4'b0010: begin idx = {item.addr[4:2], 2'd1}; dato = item.data[15:8];  end
      4'b0100: begin idx = {item.addr[4:2], 2'd2}; dato = item.data[23:16]; end
      4'b1000: begin idx = {item.addr[4:2], 2'd3}; dato = item.data[31:24]; end
      default: begin idx = {item.addr[4:2], 2'd0}; dato = item.data[7:0]; one_hot = 0; end
    endcase

    if (item.we) begin //el RTL escribe con cualquier sel (AMB-06); de la dirección 8 en adelante no hay registros
      if (idx < 8) do_write(idx[2:0], dato);
      return;
    end

    if (item.sel == 4'b1111 && (idx == 8 || idx == 12)) begin check_dbg(idx, item.data); return; end
    if (!one_hot || idx >= 8) begin lectura_cero(item, idx); return; end

    case (idx[2:0])
      3'd0: if (lcr[7])      check_reg("DLL", dato, dl[7:0]);
            else if (mcr[4]) check_rbr_lb(dato);
            else             check_rbr(dato);
      3'd1: if (lcr[7]) check_reg("DLM", dato, dl[15:8]);
            else        check_reg("IER", dato, ier);
      3'd2: if (!mcr[4]) check_iir(dato);   //en loopback no se compara
      3'd3: check_reg("LCR", dato, lcr);
      3'd4: check_reg("MCR", dato, 8'h00);  //MCR es solo de escritura, se lee 0 (AMB-02)
      3'd5: if (!mcr[4]) check_lsr(dato);   //en loopback no se compara
      3'd6: check_msr(dato);
      3'd7: check_reg("SR", dato, scratch);
    endcase
  endfunction

  function void write_ser_tx(serial_seq_item item);
    if (!in_reset && !item.break_visto) check_tx(item);
  endfunction

  // El driver serial mandó un carácter por srx: se agrega a rx_q con sus errores
  function void write_ser_drv(serial_seq_item item);
    rx_entry_t e;
    int dev = (item.baud_dev_pct < 0) ? -item.baud_dev_pct : item.baud_dev_pct;

    if (in_reset || mcr[4] || dl == 0) return; //en loopback no se usa srx y con DL = 0 no se recibe nada

    if (item.is_break) begin //un break entra como 0x00 con BI
      e.data = 8'h00;
      e.bi   = 1;
    end
    else begin
      e.data = item.data & ((1 << (5 + lcr[1:0])) - 1);
      e.pe   = item.parity_err && lcr[3];
      e.fe   = item.frame_err;
    end
    e.compare = (dev <= env_cfg.serial_cfg.baud_tol); //si está fuera de tolerancia no se compara
    e.t_pub   = vif.clk_counter;

    //Overrun: según la especificación el carácter nuevo se pierde y OE sube.
    //Si el RTL pisa el dato más viejo, se va a ver como CHECK_RBR
    if (rx_q.size() == 16) begin
      lsr_oe   = 1;
      lsr_oe_t = vif.clk_counter;
      return;
    end
    rx_q.push_back(e);
  endfunction

  // Cambió algún pin del módem (entradas) o rts/dtr (salidas)
  function void write_mod(mod_seq_item item);
    bit [3:0] p = {item.dcd_pad_i, item.ri_pad_i, item.dsr_pad_i, item.cts_pad_i};
    bit [1:0] o = {item.rts_pad_o, item.dtr_pad_o};
    if (in_reset) begin msr_pins = p; return; end
    if (o != out_obs || !out_valido) begin
      out_obs    = o;
      out_obs_t  = item.cycle;
      out_valido = 1;
      out_chk    = 0;
    end
    if (p != msr_pins) msr_evento(mcr[4:0], msr_pins, p, item.cycle);
    msr_pins = p;
  endfunction

  //==================================Modelo==================================

  function void reset_model();
    lcr = 8'h03; ier = 0; mcr = 0; scratch = 0; dl = 0; fcr_tl = 2'b11;
    exp_tx.delete(); rx_q.delete(); lb_q.delete();
    lsr_oe = 0; lsr_oe_t = 0; last_tx_t = 0; thre_leido = 0; t_pop = 0;
    esp_st = 0; esp_ei = 0; ei_nv = 0; top_rev = 0; rtl_st = 0; rtl_nv = 0; lsr_dd = 0;
    d_esp = 0; d_rtl = 0; d_lb = 0; d_dd = 0; ult_de = 0; ult_dr = 0;
    msr_chg_t = 0; msr_rd_t = 0;
    out_valido = 0; out_chk = 0; mcr_wr_t = 0;
  endfunction

  function void do_write(bit [2:0] dir, bit [7:0] dato);
    tx_entry_t s;
    case (dir)
      3'd0: if (lcr[7]) dl[7:0] = dato;
            else if (mcr[4]) lb_q.push_back(dato & ((1 << (5 + lcr[1:0])) - 1)); //loopback
            else begin
              int estado = tx_fifo_llena();
              thre_leido = 0;
              //Escribir con la FIFO TX llena no está definido, así que aceptamos lo que hace el RTL
              if (estado == 1) begin exp_tx[exp_tx.size() - 16].data = dato; return; end
              s.data    = dato;
              s.compare = !lcr[6] && (estado == 0);
              if (estado == 2) exp_tx[0].compare = 0;
              exp_tx.push_back(s);
            end
      3'd1: if (lcr[7]) dl[15:8] = dato;
            else begin ier = dato & 8'h0F; thre_leido = 0; end
      3'd2: begin //FCR
        fcr_tl = dato[7:6];
        if (dato[1]) begin rx_q.delete(); top_rev = 0; end
        if (dato[2] && exp_tx.size() > 0) begin //el que se estaba enviando puede salir o no
          s = exp_tx[0];
          s.compare = 0;
          exp_tx.delete();
          exp_tx.push_back(s);
        end
      end
      3'd3: lcr = dato;
      3'd4: begin
        bit [4:0] ant = mcr[4:0];
        mcr = dato & 8'h1F;
        if (mcr[4:0] != ant) begin mcr_wr_t = t_actual; out_chk = 0; end
        msr_evento(ant, msr_pins, msr_pins, t_actual); //en loopback MCR se refleja en MSR
      end
      3'd7: scratch = dato;
      default: ;
    endcase
  endfunction

  //==================================Apoyo==================================

  // Reporta un bug conocido. Solo se imprimen las primeras max_print veces, después solo se cuenta
  function void bug(string id, string desc, string msg);
    string m;
    if (!bugs.exists(id)) begin
      bug_info_t b;
      b.n = 0; b.t = t_actual; b.desc = desc;
      bugs[id] = b;
    end
    bugs[id].n++;
    if (bugs[id].n > max_print) return;
    m = $sformatf("[%0d] %s | %s | t=%0d", bugs[id].n, desc, msg, t_actual);
    if (excluido.exists(id.substr(0, 2))) `uvm_warning({"DUT_BUG_", id}, m)
    else                                   `uvm_error  ({"DUT_BUG_", id}, m)
  endfunction

  // Tiempo que puede tardar el DUT en guardar un carácter: una trama + DL + 6 ciclos
  function longint unsigned ventana();
    longint unsigned d = (dl == 0) ? 1 : dl;
    int unsigned mitad_bp = !lcr[2] ? 2 : (lcr[1:0] == 2'b00 ? 3 : 4);
    return 8 * d * (2 * (1 + 5 + lcr[1:0] + lcr[3]) + mitad_bp) + d + 6;
  endfunction

  // Estado de la FIFO TX: 0 = hay espacio, 1 = llena, 2 = no se sabe
  function int tx_fifo_llena();
    int unsigned mitad_bp = !lcr[2] ? 2 : (lcr[1:0] == 2'b00 ? 3 : 4);
    longint unsigned resto = (mitad_bp - 1) * 8 * ((dl == 0) ? 1 : dl);
    if (exp_tx.size() >= 17) return 1;
    if (exp_tx.size() < 16 || last_tx_t == 0) return 0;
    if (t_actual <  last_tx_t + resto)     return 1;
    if (t_actual <= last_tx_t + ventana()) return 2;
    return 0;
  endfunction

  // Si ya pasó la ventana, el carácter ya está en el DUT (menos si quedó en duda por D06)
  function void actualizar_recibidos();
    foreach (rx_q[i])
      if (!rx_q[i].recibido && !rx_q[i].pop_vacio && t_actual > rx_q[i].t_pub + ventana())
        rx_q[i].recibido = 1;
  endfunction

  function int unsigned rx_seguros();
    rx_seguros = 0;
    while (rx_seguros < rx_q.size() && rx_q[rx_seguros].recibido) rx_seguros++;
  endfunction

  function int unsigned tx_seguros();
    tx_seguros = 0;
    foreach (exp_tx[i]) if (exp_tx[i].compare) tx_seguros++;
  endfunction

  function bit [2:0] top_flags(int unsigned k);
    return (k == 0 || rx_q.size() == 0) ? 3'b000 : {rx_q[0].bi, rx_q[0].fe, rx_q[0].pe};
  endfunction

  function bit hay_error(int unsigned k);
    for (int i = 0; i < k && i < rx_q.size(); i++)
      if (rx_q[i].pe || rx_q[i].fe || rx_q[i].bi) return 1;
    return 0;
  endfunction

  // Calcula LSR {EI, BI, FE, PE} suponiendo que el DUT tiene k caracteres.
  //  esp: según la especificación (PE/FE/BI se ven cuando el carácter llega arriba)
  //  rtl: según el RTL (PE/FE/BI solo suben por flanco, D08)
  //  dud: bits que no se pueden saber
  function void lsr_pred(int unsigned k, output bit [3:0] esp, output bit [2:0] rtl, output bit [3:0] dud);
    bit [2:0] tf = top_flags(k);
    esp[2:0] = esp_st | ((k > 0 && !top_rev) ? tf : 3'b000);
    esp[3]   = esp_ei | (hay_error(k) & ~ei_nv);
    rtl      = rtl_st | (tf & ~rtl_nv);
    dud = lsr_dd;
    if (k > 0 && !rx_q[0].compare) dud[2:0] = 3'b111;
    for (int i = 0; i < k && i < rx_q.size(); i++) if (!rx_q[i].compare) dud[3] = 1;
    if (lsr_oe && t_actual <= lsr_oe_t + ventana()) dud[3] = 1;
  endfunction

  // Actualiza LSR con los caracteres que seguro ya están en el DUT
  function void actualizar_lsr();
    bit [3:0] e;
    int unsigned k = rx_seguros();
    lsr_pred(k, e, rtl_st, lsr_dd);
    esp_st = e[2:0];
    esp_ei = e[3];
    ei_nv  = hay_error(k);
    rtl_nv = top_flags(k);
    if (k > 0) top_rev = 1;
  endfunction

  // Revisa si THRE y TEMT tienen sentido cuando faltan n caracteres por transmitir
  function bit tx_valido(bit thre, bit temt, int unsigned n);
    if (n == 0) return thre && (temt || t_actual <= last_tx_t + ventana());
    if (n == 1) return !temt;
    return !thre && !temt;
  endfunction

  // MSR[7:4] según la especificación: los pines invertidos, o MCR si está en loopback
  function bit [3:0] msr_hi_esp(bit [4:0] m, bit [3:0] pads);
    return m[4] ? {m[3], m[2], m[0], m[1]} : ~pads;
  endfunction

  // Cambió una entrada del MSR: se calculan los deltas de la especificación y los del RTL
  function void msr_evento(bit [4:0] mcr_ant, bit [3:0] pads_ant, bit [3:0] pads_nvo, longint unsigned t);
    bit [3:0] h0 = msr_hi_esp(mcr_ant, pads_ant);
    bit [3:0] h1 = msr_hi_esp(mcr[4:0], pads_nvo);
    bit [3:0] ch = h0 ^ h1;
    bit [3:0] de = {ch[3], h0[2] & ~h1[2], ch[1], ch[0]}; //TERI solo cuando el pin RI pasa de 0 a 1
    bit [3:0] dr = pads_ant ^ pads_nvo;                   //el RTL marca cualquier cambio de pin, aun en loopback
    if (de == 0 && dr == 0) return;
    msr_chg_t = t;
    if (mcr_ant[4] != mcr[4]) d_dd = 4'hF;                          //entrar o salir de loopback no está definido
    if (msr_rd_t != 0 && t <= msr_rd_t + 3) d_dd |= de | dr;      //cambio justo en la lectura: no se sabe
    if (mcr_ant[4] || mcr[4]) d_lb |= de ^ dr;
    d_esp |= de;
    d_rtl |= dr;
    ult_de = de;
    ult_dr = dr;
  endfunction

  //==================================Chequeos==================================

  // Lo que sale por stx tiene que ser lo siguiente que se escribió en THR
  function void check_tx(serial_seq_item item);
    tx_entry_t esp;
    bit [7:0] m = (1 << (5 + lcr[1:0])) - 1;

    while (exp_tx.size() > 0 && !exp_tx[0].compare && exp_tx[0].data != item.data)
      void'(exp_tx.pop_front()); //estos pudieron borrarse o sobrescribirse
    if (exp_tx.size() == 0) begin
      `uvm_error("CHECK_TX", $sformatf("Salió 0x%02h por stx pero nunca se escribió en THR", item.data))
      return;
    end
    esp = exp_tx.pop_front();
    last_tx_t = item.cycle;
    n_comparaciones++;
    if ((item.data & m) != (esp.data & m))
      `uvm_error("CHECK_TX", $sformatf("Por stx salió 0x%02h y se esperaba 0x%02h", item.data & m, esp.data & m))
    else if (lcr[3] && item.parity_bit != env_cfg.serial_cfg.parity_of(esp.data, 5 + lcr[1:0], lcr[4], lcr[5]))
      `uvm_error("CHECK_TX", $sformatf("El bit de paridad de 0x%02h salió mal por stx", esp.data & m))
    if (!item.stop_bit_ok)
      `uvm_error("CHECK_TX", $sformatf("El bit de parada de 0x%02h salió en 0 por stx", esp.data & m))
  endfunction

  // Al leer RBR tiene que salir el primer carácter de rx_q
  function void check_rbr(bit [7:0] dato);
    rx_entry_t esp;
    if (rx_q.size() == 0) return; //si la FIFO está vacía el dato no importa

    //D06: se leyó RBR justo cuando llegaba un carácter y el RTL lo perdió. Se nota porque
    //RBR devuelve el siguiente. Se saca el perdido de rx_q para que no siga fallando
    if (rx_q[0].pop_vacio && rx_q.size() > 1 && rx_q[0].compare && rx_q[1].compare &&
        dato != rx_q[0].data && dato == rx_q[1].data) begin
      bug("D06_RX_POP_VACIA", "Si se lee RBR justo cuando llega un caracter con la FIFO vacia, el caracter se pierde",
          $sformatf("Se perdio 0x%02h y RBR devolvio el siguiente, 0x%02h", rx_q[0].data, dato));
      void'(rx_q.pop_front());
    end
    else if (!rx_q[0].recibido) begin //todavía está llegando: si no coincide, el DUT aún no lo tenía
      n_resoluciones++;
      if (rx_q[0].compare && dato != rx_q[0].data) begin
        rx_q[0].pop_vacio = 1; //puede que el RTL lo haya perdido (D06)
        return;
      end
    end

    esp = rx_q.pop_front();
    top_rev = 0;
    t_pop   = t_actual;
    actualizar_lsr();
    if (!esp.compare) return;
    n_comparaciones++;
    if (dato != esp.data)
      `uvm_error("CHECK_RBR", $sformatf("RBR devolvió 0x%02h y se esperaba 0x%02h", dato, esp.data))
  endfunction

  // En loopback, lo que se lee de RBR tiene que haberse escrito antes en THR
  function void check_rbr_lb(bit [7:0] dato);
    n_comparaciones++;
    foreach (lb_q[i])
      if (lb_q[i] == dato) begin lb_q.delete(i); return; end
    `uvm_error("CHECK_LB", $sformatf("En loopback RBR devolvió 0x%02h, pero ese dato no se escribió en THR", dato))
  endfunction

  function void check_reg(string nombre, bit [7:0] dato, bit [7:0] esp);
    n_comparaciones++;
    if (dato != esp)
      `uvm_error("CHECK_REG", $sformatf("%s leído = 0x%02h, se esperaba 0x%02h", nombre, dato, esp))
  endfunction

  // Debug 1 y 2: solo se revisan los campos que cambian por el bus
  function void check_dbg(bit [4:0] idx, bit [31:0] d);
    if (idx == 8) begin
      check_reg("DBG1.LCR", d[23:16], lcr);
      check_reg("DBG1.IER", {4'h0, d[11:8]}, ier);
    end
    else begin
      check_reg("DBG2.FCR", {6'h0, d[23:22]}, {6'h0, fcr_tl});
      check_reg("DBG2.MCR", {3'h0, d[21:17]}, mcr);
    end
  endfunction

  // Lectura con sel inválido o a una dirección que no existe: tiene que dar 0 (AMB-06).
  // Si cae en la dirección 0, el RTL igual saca un dato de la FIFO RX
  function void lectura_cero(wb_item item, bit [4:0] idx);
    n_comparaciones++;
    if (item.data != 0)
      `uvm_error("CHECK_REG", $sformatf("La lectura con sel=%b en addr=0x%0h devolvió 0x%0h y debía dar 0", item.sel, item.addr, item.data))
    if (idx == 0 && !lcr[7] && !mcr[4] && rx_q.size() > 0 && rx_q[0].recibido) begin
      void'(rx_q.pop_front());
      top_rev = 0;
      t_pop   = t_actual;
      actualizar_lsr();
    end
  endfunction

  // LSR: se prueba con cada cantidad de caracteres que el DUT podría tener. Si PE/FE/BI
  // solo coinciden con lo que haría el RTL es el bug D08; si no coincide nada, CHECK_LSR
  function void check_lsr(bit [7:0] dato);
    int unsigned k_min = rx_seguros();
    bit ok_esp = 0, ok_bug = 0, ok_tx = 0, oe_tr;
    bit [3:0] obs = {dato[7], dato[4:2]};
    bit [3:0] e0, d0;
    bit [2:0] r0;

    for (int unsigned k = k_min; k <= rx_q.size(); k++) begin
      bit [3:0] e, d;
      bit [2:0] r;
      bit fl_e, fl_r, ei_e;
      lsr_pred(k, e, r, d);
      if (t_actual <= t_pop + 10) d[2:0] |= top_flags(k); //acaba de llegar arriba: el DUT tarda unos ciclos
      if (dato[0] != (k > 0)) continue; //DR
      fl_e = ((obs[2:0] ^ e[2:0]) & ~d[2:0]) == 0;
      fl_r = ((obs[2:0] ^ r) & ~d[2:0]) == 0;
      ei_e = d[3] || obs[3] == e[3];
      if (!ei_e) continue;
      if (fl_e) begin ok_esp = 1; break; end
      if (fl_r) ok_bug = 1;
    end

    oe_tr = lsr_oe && t_actual <= lsr_oe_t + ventana(); //si el overrun es reciente, OE puede ser 0 o 1
    for (int unsigned n = tx_seguros(); n <= exp_tx.size(); n++)
      if (tx_valido(dato[5], dato[6], n)) ok_tx = 1;

    n_comparaciones++;
    if (k_min < rx_q.size() || oe_tr) n_resoluciones++;
    lsr_pred(k_min, e0, r0, d0);

    if (!ok_esp && ok_bug)
      bug("D08_LSR_FLANCO", "Si dos caracteres seguidos tienen el mismo error, el segundo no lo muestra en LSR",
          $sformatf("LSR = 0x%02h, {BI,FE,PE} = %b y se esperaba %b", dato, obs[2:0], e0[2:0]));
    if (!(ok_esp || ok_bug) || !(oe_tr || dato[1] == lsr_oe) || !ok_tx)
      `uvm_error("CHECK_LSR", $sformatf("LSR leído = 0x%02h no coincide. Esperado {EI,BI,FE,PE} = %b (dudosos %b), overrun = %0b, caracteres en RX = %0d (seguros %0d), por transmitir = %0d",
                 dato, e0, d0, lsr_oe, rx_q.size(), k_min, exp_tx.size()))

    //Si DR = 1, el DUT ya tiene el primer carácter (menos si quedó en duda por D06)
    if (dato[0] && rx_q.size() > 0 && !rx_q[0].pop_vacio) rx_q[0].recibido = 1;

    //Leer LSR borra OE, PE/FE/BI y EI
    if (!oe_tr || dato[1]) lsr_oe = 0;
    actualizar_lsr();
    k_min  = rx_seguros();
    esp_st = 0;
    esp_ei = 0;
    rtl_st = 0;
    lsr_dd = 0; //si un carácter estaba llegando, no sabemos si sus errores se borraron o no
    if (k_min == 0 && rx_q.size() > 0) lsr_dd[2:0] = top_flags(1);
    if ((hay_error(rx_q.size()) && !hay_error(k_min)) || oe_tr) lsr_dd[3] = 1;
  endfunction

  // IIR: se arma la lista de valores posibles en orden de prioridad. Si no sabemos si una
  // interrupción está activa (EST_DUDA), se aceptan las dos opciones
  function void check_iir(bit [7:0] dato);
    int unsigned k_min = rx_seguros(), total = rx_q.size(), nivel, n_min = tx_seguros();
    bit oe_tr = lsr_oe && t_actual <= lsr_oe_t + ventana();
    bit ok = 0;
    estado_e rls, rda, cti, thre, modem;
    bit [3:0] posibles[$];
    string lista = "";

    case (fcr_tl)
      2'b00: nivel = 1;
      2'b01: nivel = 4;
      2'b10: nivel = 8;
      default: nivel = 14;
    endcase

    //RLS: si la especificación y el RTL no coinciden (D08), se acepta cualquiera
    begin
      bit [3:0] e, d;
      bit [2:0] r;
      bit e_seg = |(esp_st & ~lsr_dd[2:0]);
      bit r_seg = |(rtl_st & ~lsr_dd[2:0]);
      lsr_pred(total, e, r, d);
      if (!ier[2]) rls = EST_NO;
      else if ((e_seg && r_seg) || (lsr_oe && !oe_tr)) rls = EST_SI;
      else if (e_seg || r_seg || oe_tr || |lsr_dd[2:0] || |e[2:0] || |r[2:0] || |d[2:0]) rls = EST_DUDA;
      else rls = EST_NO;
    end

    //RDA según el nivel de disparo. Del timeout no revisamos el tiempo
    if (!ier[0]) rda = EST_NO;
    else if (k_min >= nivel) rda = EST_SI;
    else if (total >= nivel) rda = EST_DUDA;
    else rda = EST_NO;
    cti = (!ier[0] || total == 0 || k_min >= nivel) ? EST_NO : EST_DUDA;

    //Justo después de leer RBR el DUT tarda unos ciclos en actualizar RLS y RDA
    if (t_actual <= t_pop + 10) begin
      if (rls != EST_NO || |top_flags(k_min)) rls = (ier[2]) ? EST_DUDA : EST_NO;
      if (rda == EST_SI || (ier[0] && k_min + 1 >= nivel)) rda = EST_DUDA;
    end

    //THRE: la FIFO TX está vacía y no se ha limpiado
    if (!ier[1] || n_min >= 2 || thre_leido) thre = EST_NO;
    else if (exp_tx.size() == 0) thre = EST_SI;
    else thre = EST_DUDA;

    //Módem: si la especificación y el RTL no coinciden (D03/D05), se acepta cualquiera
    begin
      bit e_any = |(d_esp & ~d_dd);
      bit r_any = |(d_rtl & ~d_dd);
      if (!ier[3])                            modem = EST_NO;
      else if (t_actual <= msr_chg_t + 3)     modem = EST_DUDA;
      else if (e_any && r_any)                modem = EST_SI;
      else if (!e_any && !r_any && d_dd == 0) modem = EST_NO;
      else                                    modem = EST_DUDA;
    end

    //Si una interrupción seguro está activa, las de menor prioridad no se pueden ver
    if (rls != EST_NO) posibles.push_back(4'h6);
    if (rls != EST_SI) begin
      if (rda != EST_NO) posibles.push_back(4'h4);
      if (cti != EST_NO) posibles.push_back(4'hC);
      if (rda != EST_SI) begin
        if (thre != EST_NO) posibles.push_back(4'h2);
        if (thre != EST_SI) begin
          if (modem != EST_NO) posibles.push_back(4'h0);
          if (modem != EST_SI) posibles.push_back(4'h1);
        end
      end
    end

    foreach (posibles[i]) if (dato[3:0] == posibles[i]) ok = 1;
    n_comparaciones++;
    if (posibles.size() > 1) n_resoluciones++;
    if (!ok || dato[7:4] != 4'hC) begin
      foreach (posibles[i]) lista = {lista, $sformatf(" %0h", posibles[i])};
      `uvm_error("CHECK_IIR", $sformatf("IIR leído = 0x%02h, se esperaba 0xC con alguno de estos:%s", dato, lista))
    end
    if (dato[3:0] == 4'h2) thre_leido = 1; //leer IIR cuando muestra THRE la limpia
  endfunction

  // MSR: se revisan los pines (D02) y los deltas (D03, D05) por aparte
  function void check_msr(bit [7:0] dato);
    bit [3:0] hi_e = msr_hi_esp(mcr[4:0], msr_pins);
    bit [3:0] hi_r = mcr[4] ? hi_e : msr_pins;   //lo que da el RTL: los pines sin invertir (D02)
    bit reciente = (t_actual <= msr_chg_t + 3);

    n_comparaciones++;
    if (!reciente) begin
      if (dato[7:4] != hi_e) begin
        if (dato[7:4] == hi_r)
          bug("D02_MSR_INV", "MSR[7:4] muestra los pines sin invertir",
              $sformatf("MSR[7:4] = %b y se esperaba %b", dato[7:4], hi_e));
        else
          `uvm_error("CHECK_MSR", $sformatf("MSR[7:4] = %b y se esperaba %b", dato[7:4], hi_e))
      end
      for (int i = 0; i < 4; i++) begin
        if (d_dd[i] || dato[i] == d_esp[i]) continue;
        if (dato[i] == d_rtl[i] && d_lb[i])
          bug("D05_MSR_LB_DELTA", "En loopback los deltas de MSR cambian con los pines externos y no con MCR",
              $sformatf("MSR[%0d] = %0b y se esperaba %0b", i, dato[i], d_esp[i]));
        else if (dato[i] == d_rtl[i] && i == 2)
          bug("D03_TERI", "TERI se activa con cualquier cambio de RI y no solo de 0 a 1",
              $sformatf("TERI = %0b y se esperaba %0b", dato[i], d_esp[i]));
        else
          `uvm_error("CHECK_MSR", $sformatf("MSR[%0d] = %0b y se esperaba %0b", i, dato[i], d_esp[i]))
      end
    end

    //Leer MSR borra los deltas. Si un pin cambió justo en la lectura, queda en duda
    msr_rd_t = t_actual;
    d_esp = reciente ? ult_de : 4'h0;
    d_rtl = reciente ? ult_dr : 4'h0;
    d_dd  = reciente ? (ult_de | ult_dr) : 4'h0;
    d_lb  = 4'h0;
  endfunction

  // rts/dtr tienen que ser MCR[1:0] invertidos. En loopback la especificación
  // no dice nada, así que no se revisa. Se compara una vez cada vez que cambian
  function void check_mod_out();
    bit [1:0] esp, rtl;
    if (!out_valido || out_chk || t_actual <= mcr_wr_t + 3 || t_actual <= out_obs_t + 3) return;
    out_chk = 1;
    if (mcr[4]) return;
    esp = ~{mcr[1], mcr[0]};
    rtl = {mcr[1], mcr[0]};
    n_comparaciones++;
    if (out_obs == esp) return;
    if (out_obs == rtl)
      bug("D01_RTS_DTR", "rts y dtr salen iguales a MCR[1:0] en vez de invertidos",
          $sformatf("{rts,dtr} = %b y se esperaba %b (MCR = 0x%02h)", out_obs, esp, mcr));
    else
      `uvm_error("CHECK_MOD_OUT", $sformatf("{rts,dtr} = %b y se esperaba %b (MCR = 0x%02h)", out_obs, esp, mcr))
  endfunction

  //==================================Fases finales==================================

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (dl == 0 || mcr[4]) return;
    foreach (exp_tx[i])
      if (exp_tx[i].compare)
        `uvm_error("CHECK_END", $sformatf("Se escribió 0x%02h en THR pero nunca salió por stx", exp_tx[i].data))
  endfunction

  function void report_phase(uvm_phase phase);
    string tabla = "";
    foreach (bugs[id])
      tabla = {tabla, $sformatf("\n  DUT_BUG_%-18s %-9s %6d veces (la primera en t=%0d) %s", id,
               excluido.exists(id.substr(0, 2)) ? "excluido" : "ERROR", bugs[id].n, bugs[id].t, bugs[id].desc)};
    `uvm_info("SCB", $sformatf("\nResumen del scoreboard\n  Comparaciones hechas: %0d\n  Veces que hubo que esperar a ver el estado del DUT: %0d\n  Bugs del DUT encontrados:%s",
              n_comparaciones, n_resoluciones, tabla), UVM_NONE)
  endfunction
endclass
`endif //UART_SCOREBOARD_SV