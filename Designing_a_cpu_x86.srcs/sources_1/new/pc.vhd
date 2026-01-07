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

    process(clk, reset)
    begin
        if reset = '1' then
            pc_reg <= (others => '0');
        elsif rising_edge(clk) then
            if pc_load = '1' then
                pc_reg <= pc_in;
            end if;
        end if;
    end process;
    

    pc_out <= pc_reg;

end Behavioral;
