library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- Basys3 top-level ports matched to your XDC names
entity Basys3_Top is
    generic(
        SIM_FAST : boolean := false
    );
    Port (
        CLK      : in  STD_LOGIC;
        SW       : in  STD_LOGIC_VECTOR(15 downto 0);
        BTN      : in  STD_LOGIC_VECTOR(4 downto 0);
        LED      : out STD_LOGIC_VECTOR(15 downto 0);
        SSEG_CA  : out STD_LOGIC_VECTOR(7 downto 0); -- CA..CG,DP (active-low)
        SSEG_AN  : out STD_LOGIC_VECTOR(3 downto 0)  -- AN0..AN3 (active-low)
    );
end;

architecture rtl of Basys3_Top is

    -- Button mapping (per your XDC)
    constant BTN_U : integer := 0; -- reset
    constant BTN_C : integer := 4; -- step

    signal rst        : std_logic;
    signal step_req   : std_logic;

    -- slow run clock
    signal slow_clk   : std_logic;

    -- step clock generator (square wave, controlled)
    signal step_clk   : std_logic := '0';
    signal step_fsm_active : std_logic := '0';
    signal edges_left : integer range 0 to 2 := 0;
    signal phase_high : std_logic := '0';

    -- delay between step high/low transitions (for visibility + safety)
    constant STEP_GAP_CYCLES : integer := 500_000; -- 50ms @100MHz
    signal step_gap_cnt : integer range 0 to STEP_GAP_CYCLES := 0;

    -- selected CPU clock
    signal cpu_clk    : std_logic;

    -- CPU debug signals
    signal cpu_halt   : std_logic;
    signal dbg_pc     : std_logic_vector(15 downto 0);
    signal dbg_ir     : std_logic_vector(15 downto 0);
    signal dbg_flags  : std_logic_vector(3 downto 0); -- Z N C V
    signal dbg_state  : std_logic; -- 0 fetch, 1 execute
    signal dbg_regval : std_logic_vector(15 downto 0);
    signal dbg_memval : std_logic_vector(15 downto 0);

    signal dbg_regsel : std_logic_vector(2 downto 0);
    signal dbg_memsel : std_logic_vector(15 downto 0);

    -- display
    signal disp_sel   : std_logic_vector(3 downto 0);
    signal show_low8  : std_logic;
    signal hex16      : std_logic_vector(15 downto 0);
    signal dp_mask    : std_logic_vector(3 downto 0);

    -- heartbeat
    signal hb_cnt : unsigned(25 downto 0) := (others => '0');
    
    signal seg_a2g : std_logic_vector(6 downto 0);
    signal dp_int  : std_logic;

    component TOP is
        Port (
            clk     : in  STD_LOGIC;
            reset   : in  STD_LOGIC;
            halt    : out STD_LOGIC;

            dbg_pc      : out STD_LOGIC_VECTOR(15 downto 0);
            dbg_ir      : out STD_LOGIC_VECTOR(15 downto 0);
            dbg_flags   : out STD_LOGIC_VECTOR(3 downto 0);
            dbg_state   : out STD_LOGIC;

            dbg_reg_sel : in  STD_LOGIC_VECTOR(2 downto 0);
            dbg_reg_val : out STD_LOGIC_VECTOR(15 downto 0);

            dbg_mem_sel : in  STD_LOGIC_VECTOR(15 downto 0);
            dbg_mem_val : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

begin

    -- switches
    dbg_regsel <= SW(2 downto 0);
    disp_sel   <= SW(11 downto 8);
    show_low8  <= SW(14);

    -- reset + step pulse (debounced)
    U_RST: entity work.debounce_onepulse
        port map(clk => CLK, rst => '0', btn_in => BTN(BTN_U), pulse => rst);

    U_STEP: entity work.debounce_onepulse
        port map(clk => CLK, rst => rst, btn_in => BTN(BTN_C), pulse => step_req);

    -- slow clock for run-mode
    U_DIV: entity work.clk_div_toggle
        port map(
            clk => CLK,
            rst => rst,
            hz_sel => SW(13 downto 12),
            clk_out => slow_clk
        );

    ------------------------------------------------------------------
    -- STEP FSM: 1 press = 1 instruction
    -- Your CPU needs 2 rising edges from FETCH to finish an instruction:
    --   edge 1: FETCH latches IR, goes EXECUTE
    --   edge 2: EXECUTE commits writes/pc, goes back to FETCH
    ------------------------------------------------------------------
    process(CLK)
        variable need_edges : integer;
    begin
        if rising_edge(CLK) then
            if rst = '1' then
                step_clk <= '0';
                step_fsm_active <= '0';
                edges_left <= 0;
                phase_high <= '0';
                step_gap_cnt <= 0;
            else
                if SW(15) = '0' then  -- STEP MODE
                    if step_fsm_active = '0' then
                        -- start on button press
                        if step_req = '1' and cpu_halt = '0' then
                            -- if CPU is in FETCH -> need 2 edges, if in EXECUTE -> need 1
                            if dbg_state = '0' then
                                need_edges := 2;
                            else
                                need_edges := 1;
                            end if;

                            edges_left <= need_edges;
                            step_fsm_active <= '1';
                            phase_high <= '0';      -- ensure we start with a rising edge
                            step_clk <= '0';
                            step_gap_cnt <= 0;
                        end if;
                    else
                        -- running step sequence: generate edges_left rising edges
                        if step_gap_cnt < STEP_GAP_CYCLES then
                            step_gap_cnt <= step_gap_cnt + 1;
                        else
                            step_gap_cnt <= 0;

                            if phase_high = '0' then
                                -- drive HIGH -> this creates a rising edge
                                step_clk <= '1';
                                phase_high <= '1';
                            else
                                -- drive LOW (complete one full pulse)
                                step_clk <= '0';
                                phase_high <= '0';

                                if edges_left > 0 then
                                    edges_left <= edges_left - 1;
                                end if;

                                if edges_left = 1 then
                                    step_fsm_active <= '0';
                                end if;
                            end if;
                        end if;
                    end if;
                else
                    -- RUN MODE: keep step clock idle
                    step_clk <= '0';
                    step_fsm_active <= '0';
                    edges_left <= 0;
                    phase_high <= '0';
                    step_gap_cnt <= 0;
                end if;
            end if;
        end if;
    end process;

    -- select CPU clock
    -- SW15 = 0 -> manual stepping (button)
-- SW15 = 1 -> run (slow on FPGA, full speed in simulation when SIM_FAST=true)
    cpu_clk <= step_clk when SW(15) = '0' else
               CLK      when SIM_FAST      else
               slow_clk;
    

    -- debug memory select (fixed results or manual peek)
    process(disp_sel, SW)
    begin
        case disp_sel is
            when "0100" => dbg_memsel <= x"0051";
            when "0101" => dbg_memsel <= x"0052";
            when "0110" => dbg_memsel <= x"0053";
            when "0111" => dbg_memsel <= x"00" & SW(7 downto 0); -- manual 0x00xx
            when others => dbg_memsel <= x"0000";
        end case;
    end process;

    -- CPU
    U_CPU: TOP
        port map(
            clk => cpu_clk,
            reset => rst,
            halt => cpu_halt,

            dbg_pc => dbg_pc,
            dbg_ir => dbg_ir,
            dbg_flags => dbg_flags,
            dbg_state => dbg_state,

            dbg_reg_sel => dbg_regsel,
            dbg_reg_val => dbg_regval,

            dbg_mem_sel => dbg_memsel,
            dbg_mem_val => dbg_memval
        );

    -- 7-seg display mux
    dp_mask <= (others => '0');

    process(disp_sel, dbg_pc, dbg_ir, dbg_regval, dbg_memval, dbg_flags, dbg_state, cpu_halt, show_low8)
        variable packed : std_logic_vector(15 downto 0);
    begin
        packed := (others => '0');

        case disp_sel is
            when "0000" => -- PC
                packed := dbg_pc;
                if show_low8 = '1' then
                    packed := x"00" & dbg_pc(7 downto 0);
                end if;

            when "0001" => -- IR
                packed := dbg_ir;
                if show_low8 = '1' then
                    packed := x"00" & dbg_ir(7 downto 0);
                end if;

            when "0010" => -- REG
                packed := dbg_regval;

            when "0011" => -- FLAGS/STATE/HALT packed
                -- [15]=HALT, [14]=STATE, [3:0]=Z N C V
                packed(15) := cpu_halt;
                packed(14) := dbg_state;
                packed(3 downto 0) := dbg_flags;

            when "0100" | "0101" | "0110" | "0111" => -- MEM debug
                packed := dbg_memval;

            when others =>
                packed := x"BEEF";
        end case;

        hex16 <= packed;
    end process;

    -- 7-seg driver (active-low outputs)
   U_7SEG: entity work.sevenseg_hex4
    port map(
        clk   => CLK,
        rst   => rst,
        hex16 => hex16,
        dp_in => dp_mask,
        an    => SSEG_AN,
        seg   => seg_a2g,
        dp    => dp_int
    );

    -- Map seg_a2g(a..g) -> SSEG_CA(0..6) = CA..CG (active-low)
    SSEG_CA(0) <= seg_a2g(6); -- a
    SSEG_CA(1) <= seg_a2g(5); -- b
    SSEG_CA(2) <= seg_a2g(4); -- c
    SSEG_CA(3) <= seg_a2g(3); -- d
    SSEG_CA(4) <= seg_a2g(2); -- e
    SSEG_CA(5) <= seg_a2g(1); -- f
    SSEG_CA(6) <= seg_a2g(0); -- g
    SSEG_CA(7) <= dp_int;


    -- LEDs: quick status
    process(CLK)
    begin
        if rising_edge(CLK) then
            hb_cnt <= hb_cnt + 1;
        end if;
    end process;

    LED(0) <= cpu_halt;
    LED(1) <= dbg_flags(3); -- Z
    LED(2) <= dbg_flags(2); -- N
    LED(3) <= dbg_flags(1); -- C
    LED(4) <= dbg_flags(0); -- V
    LED(5) <= dbg_state;    -- EXECUTE indicator
    LED(6) <= SW(15);       -- RUN mode indicator
    LED(7) <= step_fsm_active;

    LED(15) <= hb_cnt(25);  -- heartbeat
    LED(14 downto 8) <= (others => '0');

end rtl;
