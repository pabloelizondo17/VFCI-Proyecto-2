# VFCI-Proyecto-2: Verificación del UART 16550 con UVM

**Curso:** Verificación Funcional de Circuitos Integrados (EL5811)  
**Institución:** Tecnológico de Costa Rica (TEC).
**Semestre / Año:** II Semestre 2026  


## Descripción del Proyecto

Este repositorio contiene el desarrollo del **Segundo Proyecto** para el curso **Verificación Funcional de Circuitos Integrados (EL5811)**. El proyecto comprende el diseño e implementación de un ambiente de verificación con una arquitectura basada en UVM 1.2.


## Integrantes
  - Josue Campos Herrera
  - Pablo Elizondo Espinoza


##  Estructura del Repositorio

```text
VFCI-Proyecto-2/
├── doc/
├── src/
│   ├── raminfr.v
│   ├── timescale.v
│   ├── uart_debug_if.v
│   ├── uart_defines.v
│   ├── uart_receiver.v
│   ├── uart_regs.v
│   ├── uart_rfifo.v
│   ├── uart_sync_flops.v
│   ├── uart_tfifo.v
│   ├── uart_top.v
│   ├── uart_transmitter.v
│   └── uart_wb.v
├── tb/
│   ├── dut.f
│   ├── mod_agent.sv
│   ├── mod_if.sv
│   ├── mod_seq_item.sv
│   ├── ser_agent.sv
│   ├── ser_if.sv
│   ├── ser_seq_item.sv
│   ├── top_tb.sv
│   ├── uart_cfg.sv
│   ├── uart_coverage.sv
│   ├── uart_env.sv
│   ├── uart_pkg.sv
│   ├── uart_ral.sv
│   ├── uart_scoreboard.sv
│   ├── uart_seqs.sv
│   ├── uart_sva.sv
│   ├── uart_test.sv
│   ├── uart_virtual_seqr.sv
│   ├── wb_agent.sv
│   ├── wb_if.sv
│   └── wb_item.sv
├── sim/
│   ├── Makefile
│   └── args/
│       ├── general.args
│       ├── CE-01.args
│       ├── CE-02.args
│       ├── CE-03.args
│       ├── CE-04.args
│       ├── CE-05.args
│       ├── CE-06.args
│       ├── CE-07.args
│       └── CE-08.args
├── README.md
└── .gitignore
```
