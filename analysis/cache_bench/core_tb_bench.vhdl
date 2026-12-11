-- Variant of the ECEN 689 course testbench (lab9/core_tb_course.vhdl) for cache studies.
-- Identical memory model (1-cycle registered ack, 8 KB unified program/data memory,
-- magic store to byte 0x2000), but the program is loaded from a hex file and the
-- expected checksum / timeout are generics:
--   ghdl -r --std=08 core_tb_bench -gMEM_FILE=prog.hex -gEXPECTED=12345
-- Hex file: one 64-bit doubleword per line (16 hex digits), line i -> doubleword i.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity core_tb_bench is
    generic (
        MEM_FILE       : string  := "prog.hex";
        EXPECTED       : natural := 0;
        TIMEOUT_CYCLES : natural := 20_000_000
    );
end entity core_tb_bench;

architecture behave of core_tb_bench is
    constant CLK_PERIOD : time := 10 ns;
    constant MAGIC_WORD_ADDR : natural := 16#2000# / 8;

    signal clk : std_ulogic := '0';
    signal rst : std_ulogic := '1';

    signal wi_adr   : std_ulogic_vector(28 downto 0);
    signal wi_dat_w : std_ulogic_vector(63 downto 0);
    signal wi_sel   : std_ulogic_vector(7 downto 0);
    signal wi_cyc, wi_stb, wi_we : std_ulogic;
    signal wi_dat_r : std_ulogic_vector(63 downto 0) := (others => '0');
    signal wi_ack   : std_ulogic := '0';
    signal wd_adr   : std_ulogic_vector(28 downto 0);
    signal wd_dat_w : std_ulogic_vector(63 downto 0);
    signal wd_sel   : std_ulogic_vector(7 downto 0);
    signal wd_cyc, wd_stb, wd_we : std_ulogic;
    signal wd_dat_r : std_ulogic_vector(63 downto 0) := (others => '0');
    signal wd_ack   : std_ulogic := '0';

    signal run_out : std_ulogic;
    signal done    : boolean := false;

    type mem_t is array (0 to 1023) of std_ulogic_vector(63 downto 0);

    impure function load_mem(fname : string) return mem_t is
        file f : text open read_mode is fname;
        variable l : line;
        variable v : std_ulogic_vector(63 downto 0);
        variable m : mem_t := (others => (others => '0'));
        variable i : natural := 0;
    begin
        while not endfile(f) and i < 1024 loop
            readline(f, l);
            hread(l, v);
            m(i) := v;
            i := i + 1;
        end loop;
        report "loaded " & integer'image(i) & " doublewords from " & fname severity note;
        return m;
    end function;

    signal mem : mem_t := load_mem(MEM_FILE);
    signal cycles : natural := 0;
    signal insn_reqs, data_reads, data_writes : natural := 0;
begin
    dut: entity work.microwatt_top
        port map (
            clk => clk, rst => rst,
            wb_insn_adr => wi_adr, wb_insn_dat_w => wi_dat_w, wb_insn_sel => wi_sel,
            wb_insn_cyc => wi_cyc, wb_insn_stb => wi_stb, wb_insn_we => wi_we,
            wb_insn_dat_r => wi_dat_r, wb_insn_ack => wi_ack, wb_insn_stall => '0',
            wb_data_adr => wd_adr, wb_data_dat_w => wd_dat_w, wb_data_sel => wd_sel,
            wb_data_cyc => wd_cyc, wb_data_stb => wd_stb, wb_data_we => wd_we,
            wb_data_dat_r => wd_dat_r, wb_data_ack => wd_ack, wb_data_stall => '0',
            ext_irq => '0', run_out => run_out);

    clk_gen: process
    begin
        while not done loop
            clk <= '0'; wait for CLK_PERIOD/2;
            clk <= '1'; wait for CLK_PERIOD/2;
        end loop;
        wait;
    end process;

    insn_mem: process(clk)
        variable idx : natural;
    begin
        if rising_edge(clk) then
            wi_ack <= '0';
            if wi_cyc = '1' and wi_stb = '1' then
                idx := to_integer(unsigned(wi_adr(9 downto 0)));
                wi_dat_r <= mem(idx);
                wi_ack <= '1';
                insn_reqs <= insn_reqs + 1;
            end if;
        end if;
    end process;

    data_mem: process(clk)
        variable idx   : natural;
        variable waddr : natural;
        variable val   : natural;
    begin
        if rising_edge(clk) then
            wd_ack <= '0';
            if wd_cyc = '1' and wd_stb = '1' then
                wd_ack <= '1';
                if wd_we = '1' then
                    data_writes <= data_writes + 1;
                    waddr := to_integer(unsigned(wd_adr));
                    if waddr = MAGIC_WORD_ADDR then
                        if wd_sel(3 downto 0) /= "0000" then
                            val := to_integer(unsigned(wd_dat_w(30 downto 0)));
                        else
                            val := to_integer(unsigned(wd_dat_w(62 downto 32)));
                        end if;
                        if val = EXPECTED then
                            report "BENCHMARK PASS checksum=" & integer'image(val) &
                                   " cycles=" & integer'image(cycles) &
                                   " insn_bus_reqs=" & integer'image(insn_reqs) &
                                   " data_bus_reads=" & integer'image(data_reads) &
                                   " data_bus_writes=" & integer'image(data_writes)
                                   severity note;
                        else
                            report "BENCHMARK FAIL got=" & integer'image(val) &
                                   " expected=" & integer'image(EXPECTED) &
                                   " cycles=" & integer'image(cycles)
                                   severity failure;
                        end if;
                        done <= true;
                    elsif waddr < 1024 then
                        -- honour byte selects (benchmarks may use stw/std)
                        for b in 0 to 7 loop
                            if wd_sel(b) = '1' then
                                mem(waddr)(8*b+7 downto 8*b) <= wd_dat_w(8*b+7 downto 8*b);
                            end if;
                        end loop;
                    end if;
                else
                    data_reads <= data_reads + 1;
                    idx := to_integer(unsigned(wd_adr(9 downto 0)));
                    wd_dat_r <= mem(idx);
                end if;
            end if;
        end if;
    end process;

    supervisor: process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cycles <= 0;
            else
                cycles <= cycles + 1;
                assert cycles < TIMEOUT_CYCLES
                    report "BENCHMARK TIMEOUT after " & integer'image(cycles) & " cycles"
                    severity failure;
            end if;
        end if;
    end process;

    reset_gen: process
    begin
        rst <= '1';
        wait for 10 * CLK_PERIOD;
        rst <= '0';
        wait;
    end process;
end architecture behave;
