# Re-time the Round 1 max_ff hold violators in a given run.
# Usage (inside the container):  sta -no_splash -exit paths.tcl   with env RUN_ENV_TCL set
set ::env(_TCL_ENV_IN) $::env(RUN_ENV_TCL)
source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
set_cmd_units -time ns -capacitance pF -current mA -voltage V -resistance kOhm -distance um
set sta_report_default_digits 4
read_timing_info
read_spefs
set pairs {
  _556813_ _565294_
  _556037_ _565222_
  _556813_ _565230_
  _556741_ _565350_
}
puts "=== SUMMARY $::env(RUN_LABEL)"
foreach {s e} $pairs {
    set p [find_timing_paths -path_delay min -from [get_cells $s] -to [get_pins $e/D] -group_path_count 1]
    if {[llength $p] == 0} { puts "PATH $s -> $e : no path"; continue }
    set p [lindex $p 0]
    puts [format "PATH %s -> %s : slack %.4f" $s $e [get_property $p slack]]
}
puts "=== DETAIL $::env(RUN_LABEL)"
foreach {s e} $pairs {
    report_checks -path_delay min -from [get_cells $s] -to [get_pins $e/D] -format full_clock_expanded -fields {cap slew fanout} -digits 4
}
