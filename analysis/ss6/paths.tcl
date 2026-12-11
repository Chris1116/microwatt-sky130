# Report full max-delay paths for the given endpoints in one corner (env-driven, see run.sh)
set ::env(_TCL_ENV_IN) $::env(RUN_ENV_TCL)
source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
set_cmd_units -time ns -capacitance pF -current mA -voltage V -resistance kOhm -distance um
read_timing_info
read_spefs
puts "=== SUMMARY $::env(RUN_LABEL)"
foreach e $::env(ENDPOINTS) {
    set p [lindex [find_timing_paths -path_delay max -from [get_cells $::env(STARTCELL)] -to [get_pins $e/D] -group_path_count 1] 0]
    puts [format "PATH %s -> %s : slack %.4f" $::env(STARTCELL) $e [get_property $p slack]]
}
puts "=== DETAIL $::env(RUN_LABEL)"
foreach e $::env(ENDPOINTS) {
    report_checks -path_delay max -from [get_cells $::env(STARTCELL)] -to [get_pins $e/D] -format full_clock_expanded -fields {cap slew fanout input_pins nets} -digits 4
}
