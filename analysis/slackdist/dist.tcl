# Setup slack distribution (one path per endpoint) at max_ss, to judge how many paths a tighter CLOCK_PERIOD must fix.
set ::env(_TCL_ENV_IN) $::env(RUN_ENV_TCL)
source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
set_cmd_units -time ns -capacitance pF -current mA -voltage V -resistance kOhm -distance um
read_timing_info
read_spefs
set paths [find_timing_paths -path_delay max -group_path_count 1000000 -endpoint_path_count 1 -slack_max 4.0]
set b(lt0) 0; set b(0_1) 0; set b(1_2) 0; set b(2_3) 0; set b(3_4) 0
foreach p $paths {
  set s [get_property $p slack]
  if {$s < 0} {incr b(lt0)} elseif {$s < 1} {incr b(0_1)} elseif {$s < 2} {incr b(1_2)} elseif {$s < 3} {incr b(2_3)} else {incr b(3_4)}
}
puts "=== DIST $::env(RUN_LABEL) endpoints_with_slack<4ns=[llength $paths] <0:$b(lt0) 0-1:$b(0_1) 1-2:$b(1_2) 2-3:$b(2_3) 3-4:$b(3_4)"
# which register groups do the near-critical paths start from
array set grp {}
foreach p $paths {
  set s [get_property $p slack]
  if {$s >= 2.0} continue
  set sp [get_property $p startpoint]
  set net [get_full_name [get_nets -of_objects [get_pins [get_full_name [get_cells -of_objects $sp]]/Q]]]
  regsub {\[[0-9]+\]$} $net {[*]} g
  if {[info exists grp($g)]} {incr grp($g)} else {set grp($g) 1}
}
foreach {g n} [array get grp] { puts "GROUP $n $g" }
