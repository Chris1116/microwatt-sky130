read_db $::env(ODB)
set block [ord::get_db_block]
foreach nn $::env(NETS) {
  set net [$block findNet $nn]
  puts "=== NET $nn  sigtype=[$net getSigType] iterms=[llength [$net getITerms]]"
  foreach it [$net getITerms] {
    set inst [$it getInst]
    set bb [$inst getBBox]
    puts "  ITERM [$inst getName]/[[$it getMTerm] getName] master=[[$inst getMaster] getName] io=[$it getIoType] loc=([expr [$bb xMin]/1000.0],[expr [$bb yMin]/1000.0])"
  }
  set w [$net getWire]
  if {$w ne "NULL"} {
    array unset L
    foreach s [$w getWireGraph] {}
  }
  check_antennas -net $nn -verbose
}
