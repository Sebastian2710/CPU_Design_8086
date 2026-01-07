library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity RAM_tb is
end RAM_tb;

architecture sim of RAM_tb is

    signal clk      : STD_LOGIC := '0';
    signal addr     : STD_LOGIC_VECTOR(15 downto 0);
    signal data_in  : STD_LOGIC_VECTOR(15 downto 0);
    signal data_out : STD_LOGIC_VECTOR(15 downto 0);
    signal we       : STD_LOGIC := '0';

begin

    --------------------------------------------------------------------------
    -- Instantiate the RAM
    --------------------------------------------------------------------------
    DUT: entity work.RAM
        port map(
            clk      => clk,
            addr     => addr,
            data_in  => data_in,
            data_out => data_out,
            we       => we
        );

    --------------------------------------------------------------------------
    -- 10 ns clock
    --------------------------------------------------------------------------
    clk <= not clk after 5 ns;

    --------------------------------------------------------------------------
    -- Test Process
    --------------------------------------------------------------------------
    stim: process
    begin

        ----------------------------------------------------------------------
        -- 1. Test Async Read of Instruction at address 0
        -- Expected data_out = 0100100011111111  (LOADI R0, -1)
        ----------------------------------------------------------------------
        addr <= x"0000";
        wait for 20 ns;

        ----------------------------------------------------------------------
        -- 2. Test Async Read of Test Array element at address 0x40
        -- Expected data_out = 0005
        ----------------------------------------------------------------------
        addr <= x"0040";
        wait for 20 ns;

        ----------------------------------------------------------------------
        -- 3. Test Sync Write: write 0xABCD to address 0x60
        ----------------------------------------------------------------------
        addr    <= x"0060";
        data_in <= x"ABCD";
        we      <= '1';
        wait until rising_edge(clk);  -- write happens here
        we      <= '0';
        wait for 10 ns;

        ----------------------------------------------------------------------
        -- 4. Read back from address 0x60
        -- Expected data_out = ABCD
        ----------------------------------------------------------------------
        addr <= x"0060";
        wait for 20 ns;

        ----------------------------------------------------------------------
        -- 5. Overwrite stored value: write 0x1234 to address 0x60
        ----------------------------------------------------------------------
        data_in <= x"1234";
        we      <= '1';
        wait until rising_edge(clk);
        we      <= '0';
        wait for 10 ns;

        ----------------------------------------------------------------------
        -- 6. Read back again
        -- Expected data_out = 1234
        ----------------------------------------------------------------------
        addr <= x"0060";
        wait for 20 ns;

        ----------------------------------------------------------------------
        -- End simulation
        ----------------------------------------------------------------------
        wait;
    end process;

end sim;
