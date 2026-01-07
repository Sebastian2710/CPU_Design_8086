library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_TOP is
end tb_TOP;

architecture sim of tb_TOP is

    -- DUT signals
    signal clk   : std_logic := '0';
    signal reset : std_logic := '0';
    signal halt_tb : std_logic;

    -- Clock period
    constant CLK_PERIOD : time := 10 ns;

begin
    ----------------------------------------------------------------
    -- DUT instantiation
    ----------------------------------------------------------------
    DUT : entity work.TOP
        port map (
            clk   => clk,
            reset => reset,
            halt  => halt_tb
        );

    ----------------------------------------------------------------
    -- Clock generator
    ----------------------------------------------------------------
    clk_process : process
    begin
        while true loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
    end process;

    ----------------------------------------------------------------
    -- Reset + simulation control
    ----------------------------------------------------------------
    stim_process : process
    begin
        -- Apply reset
        reset <= '1';
        wait for 3 * CLK_PERIOD;

        -- Release reset
        reset <= '0';

        -- Run until HALT
        wait until halt_tb = '1';

        -- Small delay to let last writes settle
        wait for CLK_PERIOD;

        report "CPU halted. Simulation finished successfully." severity note;
        wait;
    end process;

end architecture;
