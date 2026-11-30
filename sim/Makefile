# =======================================================
#  Makefile del ambiente UVM
# =======================================================

# ----- Protección: solo se permite correr dentro de sim/ -----
ifneq ($(notdir $(CURDIR)),sim)
$(error Corra make desde la carpeta sim/ del repo (ahora está en $(CURDIR)))
endif

# ----- Simulador -----
SIM       = vcs

# ----- Carpetas (relativas a sim/) -----
RTL_DIR   = ../src
TB_DIR    = ../tb

# ----- Archivos -----
# timescale.v y uart_defines.v entran solo por `include
RTL_FILES = $(filter-out $(RTL_DIR)/uart_defines.v $(RTL_DIR)/timescale.v, \
                         $(wildcard $(RTL_DIR)/*.v))

# ----- Opciones comunes -----
COMMON_OPTS = -full64 \
              -sverilog \
              +define+LITLE_ENDIAN \
              +incdir+$(RTL_DIR)

# =======================================================
#  rtl: compilar y correr solo el RTL
# =======================================================
rtl:
	$(SIM) $(COMMON_OPTS) -timescale=1ns/10ps $(RTL_FILES) \
	    -top uart_top -Mdir=csrc_rtl -o simv_rtl -l comp_rtl.log
	./simv_rtl -l sim_rtl.log

# =======================================================
#  comp: compilar RTL + ambiente UVM
# =======================================================
TOP       = top_tb
TB_FILES  = $(TB_DIR)/top_tb.sv

COMP_OPTS = $(COMMON_OPTS) \
            +incdir+$(TB_DIR) \
            -ntb_opts uvm-1.2 \
            -timescale=1ns/1ps \
            -debug_access+r

comp:
	$(SIM) $(COMP_OPTS) $(RTL_FILES) $(TB_FILES) \
	    -top $(TOP) -Mdir=csrc -o simv -l comp.log

# =======================================================
#  run: correr una semilla
# =======================================================
TEST      = uart_base_test
SEED      = 1
ARGS      =
RUN_OPTS  =

# Plusargs del archivo .args (se ignoran líneas vacías y comentarios #)
ARGS_OPTS = $(if $(ARGS),$(shell grep -v -e '^[[:space:]]*\#' -e '^[[:space:]]*$$' $(ARGS)))

# Nombre del log: el del .args si hay, si no el del test
TAG       = $(if $(ARGS),$(basename $(notdir $(ARGS))),$(TEST))

run:
	mkdir -p logs
	./simv +UVM_TESTNAME=$(TEST) +ntb_random_seed=$(SEED) $(ARGS_OPTS) $(RUN_OPTS) \
	    -l logs/$(TAG)_$(SEED).log

# =======================================================
#  seeds: varias semillas seguidas con el mismo .args
# =======================================================
SEEDS     = 1 2 3 4 5

seeds:
	@for s in $(strip $(SEEDS)); do \
	    echo "== Semilla $$s =="; \
	    $(MAKE) --no-print-directory run SEED=$$s > /dev/null; \
	done
	@echo "======= Resumen ======="
	@for s in $(strip $(SEEDS)); do \
	    printf "%-35s " "$(TAG)_$$s.log:"; \
	    grep -h -o "PRUEBA [A-Z]*.*\*\*\*" logs/$(TAG)_$$s.log || echo "SIN RESULTADO (revisar log)"; \
	done

# =======================================================
#  Limpieza (solo archivos generados dentro de sim/)
# =======================================================
clean:
	rm -rf csrc_rtl simv_rtl simv_rtl.daidir comp_rtl.log sim_rtl.log \
	       csrc simv simv.daidir comp.log logs \
	       ucli.key vc_hdrs.h tapi_xml_writer.log

.PHONY: rtl comp run seeds clean