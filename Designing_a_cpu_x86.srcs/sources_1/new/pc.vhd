library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity PC is
    Port (
        clk       : in  STD_LOGIC;
        reset     : in  STD_LOGIC;
        pc_load   : in  STD_LOGIC;                 
        pc_in     : in  STD_LOGIC_VECTOR(15 downto 0);
        pc_out    : out STD_LOGIC_VECTOR(15 downto 0)
    );
end PC;

architecture Behavioral of PC is
    signal pc_reg : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
begin

    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                pc_reg <= (others => '0');

            elsif pc_load = '1' then
                -- Top file computes the next PC
                pc_reg <= pc_in;

            -- else: hold value (no auto-increment)
            end if;
        end if;
    end process;

    pc_out <= pc_reg;

end Behavioral;
