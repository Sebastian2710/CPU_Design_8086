library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_Basys3_Top is
end tb_Basys3_Top;

architecture sim of tb_Basys3_Top is

    -- DUT ports
    signal CLK     : std_logic := '0';
    signal SW      : std_logic_vector(15 downto 0) := (others => '0');
    signal BTN     : std_logic_vector(4 downto 0)  := (others => '0');
    signal LED     : std_logic_vector(15 downto 0);
    signal SSEG_CA : std_logic_vector(7 downto 0); -- [6:0]=a..g, [7]=dp (active-low)
    signal SSEG_AN : std_logic_vector(3 downto 0); -- active-low

    constant CLK_PERIOD : time := 10 ns; -- 100 MHz

    -- Button indices (per your XDC mapping)
    constant BTN_U : integer := 0; -- reset (BTNU)
    constant BTN_C : integer := 4; -- step (BTNC)

    --------------------------------------------------------------------
    -- Decode active-low segments (a..g) to hex nibble.
    -- Must match your sevenseg_hex4 mapping.
    --------------------------------------------------------------------
    function seg_to_hex(seg_active_low : std_logic_vector(6 downto 0)) return std_logic_vector is
        -- returns 4-bit nibble; "XXXX" if unknown
        variable n : std_logic_vector(3 downto 0);
    begin
        case seg_active_low is
            when "0000001" => n := "0000"; -- 0
            when "1001111" => n := "0001"; -- 1
            when "0010010" => n := "0010"; -- 2
            when "0000110" => n := "0011"; -- 3
            when "1001100" => n := "0100"; -- 4
            when "0100100" => n := "0101"; -- 5
            when "0100000" => n := "0110"; -- 6
            when "0001111" => n := "0111"; -- 7
            when "0000000" => n := "1000"; -- 8
            when "0000100" => n := "1001"; -- 9
            when "0001000" => n := "1010"; -- A
            when "1100000" => n := "1011"; -- b
            when "0110001" => n := "1100"; -- C
            when "1000010" => n := "1101"; -- d
            when "0110000" => n := "1110"; -- E
            when "0111000" => n := "1111"; -- F
            when others    => n := "XXXX";
        end case;
        return n;
    end function;

    --------------------------------------------------------------------
    -- Sample 7-seg until we capture all 4 digits, then return 16-bit hex.
    -- We watch which anode is active (active-low):
    --   AN0 active => "1110" => hex[3:0]
    --   AN1 active => "1101" => hex[7:4]
    --   AN2 active => "1011" => hex[11:8]
    --   AN3 active => "0111" => hex[15:12]
    --------------------------------------------------------------------
    procedure read_hex16_from_7seg(signal an : in std_logic_vector(3 downto 0);
                                   signal ca : in std_logic_vector(7 downto 0);
                                   variable out_hex : out std_logic_vector(15 downto 0)) is
        variable got0, got1, got2, got3 : boolean := false;
        variable tmp : std_logic_vector(15 downto 0) := (others => '0');
        variable nib : std_logic_vector(3 downto 0);
        variable guard : integer := 0;
    begin
        got0 := false; got1 := false; got2 := false; got3 := false;
        tmp  := (others => '0');
        guard := 0;

        -- Loop until we capture each digit at least once
        while not (got0 and got1 and got2 and got3) loop
            wait for 50 us; -- scan period guard; adjust if needed

            nib := seg_to_hex(ca(6 downto 0));

            if an = "1110" then
                tmp(3 downto 0) := nib; got0 := true;
            elsif an = "1101" then
                tmp(7 downto 4) := nib; got1 := true;
            elsif an = "1011" then
                tmp(11 downto 8) := nib; got2 := true;
            elsif an = "0111" then
                tmp(15 downto 12) := nib; got3 := true;
            end if;

            guard := guard + 1;
            if guard > 2000 then
                assert false report "Timeout sampling 7-seg (didn't capture all digits)." severity failure;
            end if;
        end loop;

        out_hex := tmp;
    end procedure;

begin

    ----------------------------------------------------------------
    -- DUT instantiation
    ----------------------------------------------------------------
    DUT : entity work.Basys3_Top
    generic map (
        SIM_FAST => true
    )
    port map (
        CLK     => CLK,
        SW      => SW,
        BTN     => BTN,
        LED     => LED,
        SSEG_CA => SSEG_CA,
        SSEG_AN => SSEG_AN
    );


    ----------------------------------------------------------------
    -- Clock generator
    ----------------------------------------------------------------
    clk_process : process
    begin
        while true loop
            CLK <= '0';
            wait for CLK_PERIOD / 2;
            CLK <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
    end process;

    ----------------------------------------------------------------
    -- Reset + run + check results using 7-seg
    ----------------------------------------------------------------
    stim_process : process
        variable v : std_logic_vector(15 downto 0);
    begin
        ----------------------------------------------------------------
        -- Configure RUN mode (so we don't need to debounce step presses)
        ----------------------------------------------------------------
        -- SW15 = RUN (1)
        SW(15) <= '1';

        -- Speed select SW13..12:
        -- 00=1Hz, 01=2Hz, 10=5Hz, 11=10Hz
        -- Use 10Hz to reduce sim time.
        SW(13 downto 12) <= "11";

        -- show_low8 off
        SW(14) <= '0';

        -- Default display PC
        SW(11 downto 8) <= "0000";

        ----------------------------------------------------------------
        -- Apply reset (debounced inside design) -> hold ~30ms
        ----------------------------------------------------------------
        BTN(BTN_U) <= '1';
        wait for 30 ms;
        BTN(BTN_U) <= '0';

        ----------------------------------------------------------------
        -- Run until HALT (LED0 mirrors cpu_halt)
        -- NOTE: at 10Hz this can take real sim time. That's normal.
        ----------------------------------------------------------------
        wait until LED(0) = '1';
        wait for 5 ms; -- settle

        report "CPU halted (LED0=1). Now checking results on 7-seg." severity note;

        ----------------------------------------------------------------
        -- Check mem[0x51] mode = 0x4
        ----------------------------------------------------------------
        SW(11 downto 8) <= "0100";
        wait for 2 ms;
        read_hex16_from_7seg(SSEG_AN, SSEG_CA, v);
        assert v = x"000C"
            report "FAIL: mem[0x51]"
            severity failure;

        ----------------------------------------------------------------
        -- Check mem[0x52] mode = 0x5
        ----------------------------------------------------------------
        SW(11 downto 8) <= "0101";
        wait for 2 ms;
        read_hex16_from_7seg(SSEG_AN, SSEG_CA, v);
        assert v = x"001F"
            report "FAIL: mem[0x52]"
            severity failure;

        ----------------------------------------------------------------
        -- Check mem[0x53] mode = 0x6
        ----------------------------------------------------------------
        SW(11 downto 8) <= "0110";
        wait for 2 ms;
        read_hex16_from_7seg(SSEG_AN, SSEG_CA, v);
        assert v = x"0008"
            report "FAIL: mem[0x53]"
            severity failure;

        report "PASS: Results match (0x000C, 0x001F, 0x0008)." severity note;
        wait;
    end process;

end architecture;
