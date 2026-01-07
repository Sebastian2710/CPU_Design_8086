library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity RegisterFile is
    Port (
        clk        : in  STD_LOGIC;
        reg_write  : in  STD_LOGIC;
        write_addr : in  STD_LOGIC_VECTOR(2 downto 0);
        write_data : in  STD_LOGIC_VECTOR(15 downto 0);

        rs_addr    : in  STD_LOGIC_VECTOR(2 downto 0);
        rt_addr    : in  STD_LOGIC_VECTOR(2 downto 0);

        rs_data    : out STD_LOGIC_VECTOR(15 downto 0);
        rt_data    : out STD_LOGIC_VECTOR(15 downto 0);

        -- DEBUG (non-intrusive extra read port)
        dbg_addr   : in  STD_LOGIC_VECTOR(2 downto 0);
        dbg_data   : out STD_LOGIC_VECTOR(15 downto 0)
    );
end RegisterFile;

architecture Behavioral of RegisterFile is

    type reg_array is array(0 to 7) of STD_LOGIC_VECTOR(15 downto 0);
    signal regs : reg_array := (others => (others => '0'));

begin

    process(clk)
    begin
        if rising_edge(clk) then
            if reg_write = '1' then
                regs(to_integer(unsigned(write_addr))) <= write_data;
            end if;
        end if;
    end process;

    rs_data <= regs(to_integer(unsigned(rs_addr)));
    rt_data <= regs(to_integer(unsigned(rt_addr)));

    dbg_data <= regs(to_integer(unsigned(dbg_addr)));

end Behavioral;
