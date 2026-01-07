library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity clk_div_toggle is
    generic(
        CLK_HZ : integer := 100_000_000
    );
    port(
        clk     : in  std_logic;
        rst     : in  std_logic;
        hz_sel  : in  std_logic_vector(1 downto 0); -- 00=1Hz,01=2Hz,10=5Hz,11=10Hz
        clk_out : out std_logic
    );
end;

architecture rtl of clk_div_toggle is
    function half_period(hz_sel: std_logic_vector(1 downto 0)) return integer is
    begin
        case hz_sel is
            when "00" => return CLK_HZ / (2*1);
            when "01" => return CLK_HZ / (2*2);
            when "10" => return CLK_HZ / (2*5);
            when others => return CLK_HZ / (2*10);
        end case;
    end function;

    signal cnt     : integer := 0;
    signal clk_reg : std_logic := '0';
begin
    process(clk)
        variable hp : integer;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt <= 0;
                clk_reg <= '0';
            else
                hp := half_period(hz_sel);
                if cnt >= hp-1 then
                    cnt <= 0;
                    clk_reg <= not clk_reg;
                else
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;

    clk_out <= clk_reg;
end rtl;
