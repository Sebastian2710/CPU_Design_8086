library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity sevenseg_hex4 is
    generic(
        CLK_HZ : integer := 100_000_000
    );
    port(
        clk    : in  std_logic;
        rst    : in  std_logic;
        hex16  : in  std_logic_vector(15 downto 0);
        dp_in  : in  std_logic_vector(3 downto 0); -- 1 = DP ON for that digit
        an     : out std_logic_vector(3 downto 0); -- active-low
        seg    : out std_logic_vector(6 downto 0); -- active-low a..g
        dp     : out std_logic              -- active-low
    );
end;

architecture rtl of sevenseg_hex4 is
    -- refresh ~1kHz per digit-ish
    signal refresh_cnt : unsigned(15 downto 0) := (others => '0');
    signal digit_sel   : unsigned(1 downto 0) := (others => '0');

    function hex_to_seg(h : std_logic_vector(3 downto 0)) return std_logic_vector is
        -- returns a..g active-low
        variable s : std_logic_vector(6 downto 0);
    begin
        case h is
            when "0000" => s := "0000001"; -- 0
            when "0001" => s := "1001111"; -- 1
            when "0010" => s := "0010010"; -- 2
            when "0011" => s := "0000110"; -- 3
            when "0100" => s := "1001100"; -- 4
            when "0101" => s := "0100100"; -- 5
            when "0110" => s := "0100000"; -- 6
            when "0111" => s := "0001111"; -- 7
            when "1000" => s := "0000000"; -- 8
            when "1001" => s := "0000100"; -- 9
            when "1010" => s := "0001000"; -- A
            when "1011" => s := "1100000"; -- b
            when "1100" => s := "0110001"; -- C
            when "1101" => s := "1000010"; -- d
            when "1110" => s := "0110000"; -- E
            when others => s := "0111000"; -- F
        end case;
        return s;
    end function;

    signal nibble : std_logic_vector(3 downto 0);
    signal an_r   : std_logic_vector(3 downto 0) := "1111";
    signal dp_r   : std_logic := '1';
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                refresh_cnt <= (others => '0');
            else
                refresh_cnt <= refresh_cnt + 1;
            end if;
        end if;
    end process;

    digit_sel <= refresh_cnt(15 downto 14); -- slow scan

    process(digit_sel, hex16, dp_in)
    begin
        case digit_sel is
            when "00" =>
                an_r <= "1110";
                nibble <= hex16(3 downto 0);
                dp_r <= not dp_in(0);
            when "01" =>
                an_r <= "1101";
                nibble <= hex16(7 downto 4);
                dp_r <= not dp_in(1);
            when "10" =>
                an_r <= "1011";
                nibble <= hex16(11 downto 8);
                dp_r <= not dp_in(2);
            when others =>
                an_r <= "0111";
                nibble <= hex16(15 downto 12);
                dp_r <= not dp_in(3);
        end case;
    end process;

    an  <= an_r;
    seg <= hex_to_seg(nibble);
    dp  <= dp_r;
end rtl;
