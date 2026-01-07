library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity RegisterFile is
    Port (
        clk        : in  STD_LOGIC;
        reg_write  : in  STD_LOGIC;                       -- write enable
        write_addr : in  STD_LOGIC_VECTOR(2 downto 0);    -- 3-bit address (0-7)
        write_data : in  STD_LOGIC_VECTOR(15 downto 0);

        rs_addr    : in  STD_LOGIC_VECTOR(2 downto 0);    -- read port A addr
        rt_addr    : in  STD_LOGIC_VECTOR(2 downto 0);    -- read port B addr

        rs_data    : out STD_LOGIC_VECTOR(15 downto 0);   -- read port A data
        rt_data    : out STD_LOGIC_VECTOR(15 downto 0)    -- read port B data
    );
end RegisterFile;

architecture Behavioral of RegisterFile is

    -- 8 general purpose registers R0-R7
    type reg_array is array(0 to 7) of STD_LOGIC_VECTOR(15 downto 0);
    signal regs : reg_array := (others => (others => '0'));

begin

    ------------------------------------------------------------------------
    -- WRITE (synchronous)
    ------------------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if reg_write = '1' then
                regs(to_integer(unsigned(write_addr))) <= write_data;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------------
    -- READ (combinational)
    ------------------------------------------------------------------------
    rs_data <= regs(to_integer(unsigned(rs_addr)));
    rt_data <= regs(to_integer(unsigned(rt_addr)));

end Behavioral;
