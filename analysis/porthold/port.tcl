# Chip-level hold paths from input ports into the core macro (max_ss), for two chip runs.
set ::env(_TCL_ENV_IN) $::env(RUN_ENV_TCL)
source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
set_cmd_units -time ns -capacitance pF -current mA -voltage V -resistance kOhm -distance um
read_timing_info
read_spefs
puts "=== $::env(RUN_LABEL)"
foreach p {rst ext_irq} {
  report_checks -path_delay min -from [get_ports $p] -to [get_pins u_core/$p] -format full_clock_expanded -fields {cap slew fanout} -digits 4
}
