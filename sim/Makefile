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

# ----- Cobertura -----
#  COV=1 (por defecto): cobertura de código del DUT + funcional.
#  Cada corrida queda en simv.vdb con el nombre <args>_<semilla>.
#  COV=0 compila y corre sin cobertura (más rápido).
COV       = 1
CM_TYPES  = line+cond+fsm+tgl+branch+assert
CM_COMP   = $(if $(filter 1,$(COV)),-cm $(CM_TYPES) -cm_hier cm_hier.cfg)
CM_RUN    = $(if $(filter 1,$(COV)),-cm $(CM_TYPES) -cm_name $(TAG)_$(SEED))

comp:
	echo "+tree top_tb.dut" > cm_hier.cfg
	$(SIM) $(COMP_OPTS) $(CM_COMP) $(RTL_FILES) $(TB_FILES) \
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

LOG       = logs/$(TAG)_$(SEED).log

run:
	mkdir -p logs
	-./simv +UVM_TESTNAME=$(TEST) +ntb_random_seed=$(SEED) $(ARGS_OPTS) $(RUN_OPTS) \
	    $(CM_RUN) -l $(LOG)
	@echo ""
	@echo "################ Resumen de $(LOG) ################"
	@grep -h -o "PRUEBA [A-Z]*.*\*\*\*" $(LOG) || echo "SIN RESULTADO (revisar log)"
	@grep -E "^UVM_(WARNING|ERROR|FATAL) +:" $(LOG) | tr -s ' ' | tr '\n' ' '; echo ""
	@grep -A11 "Cobertura funcional de esta corrida" $(LOG) || true
	@echo "Aserciones que fallaron: $$(grep -c 'A-WB-\|A-SER-\|A-MOD-\|A-INT-' $(LOG))"
	@grep -h 'A-WB-\|A-SER-\|A-MOD-\|A-INT-' $(LOG) | cut -c1-110 | sort | uniq -c || true
	@echo "Coberturas de aserciones (cover property):"
	@grep "attempts" $(LOG) || echo "  (no aparecen en el log)"

# =======================================================
#  seeds: varias semillas seguidas con el mismo .args
# =======================================================
SEEDS     = 1 2 3 4 5
QUIET     = 0

seeds:
	@for s in $(strip $(SEEDS)); do \
	    echo "== Semilla $$s =="; \
	    $(MAKE) --no-print-directory run SEED=$$s $(if $(filter 1,$(QUIET)),> /dev/null); \
	done
	@echo "======= Resumen ======="
	@for s in $(strip $(SEEDS)); do \
	    printf "%-35s " "$(TAG)_$$s.log:"; \
	    grep -h -o "PRUEBA [A-Z]*.*\*\*\*" logs/$(TAG)_$$s.log || echo "SIN RESULTADO (revisar log)"; \
	done

# =======================================================
#  cov: une todas las corridas guardadas en simv.vdb
# -------------------------------------------------------
#  make cov_clean borra solo las corridas acumuladas.
# =======================================================
cov:
	urg -dir simv.vdb -report urgReport -format both -log urg.log
	@echo "======= Cobertura total (urgReport/dashboard.txt) ======="
	@grep -A2 "Total Coverage Summary" urgReport/dashboard.txt | tail -2
	@echo "======= Cobertura funcional por covergroup (urgReport/groups.txt) ======="
	@grep -E "^SCORE|cg_" urgReport/groups.txt || echo "(no se encontraron covergroups: revisar urgReport/groups.txt)"

cov_clean:
	rm -rf simv.vdb/snps/coverage/db/testdata urgReport urg.log

# =======================================================
#  Limpieza (solo archivos generados dentro de sim/)
# =======================================================
clean:
	rm -rf csrc_rtl simv_rtl simv_rtl.daidir comp_rtl.log sim_rtl.log \
	       csrc simv simv.daidir comp.log logs \
	       simv.vdb urgReport urg.log cm_hier.cfg \
	       ucli.key vc_hdrs.h tapi_xml_writer.log

.PHONY: rtl comp run seeds cov cov_clean clean