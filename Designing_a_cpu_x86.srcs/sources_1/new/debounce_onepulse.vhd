library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity debounce_onepulse is
    generic(
        CLK_HZ        : integer := 100_000_000;
        DEBOUNCE_MS   : integer := 20
    );
    port(
        clk      : in  std_logic;
        rst      : in  std_logic;
        btn_in   : in  std_logic;
        pulse    : out std_logic
    );
end;

architecture rtl of debounce_onepulse is
    constant COUNT_MAX : integer := (CLK_HZ / 1000) * DEBOUNCE_MS;
    signal cnt         : integer range 0 to COUNT_MAX := 0;
    signal sync0, sync1: std_logic := '0';
    signal stable      : std_logic := '0';
    signal prev_stable : std_logic := '0';
begin
    -- 2-flop sync
    process(clk) begin
        if rising_edge(clk) then
            sync0 <= btn_in;
            sync1 <= sync0;
        end if;
    end process;

    -- debounce
    process(clk) begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt <= 0;
                stable <= '0';
            else
                if sync1 = stable then
                    cnt <= 0;
                else
                    if cnt = COUNT_MAX then
                        stable <= sync1;
                        cnt <= 0;
                    else
                        cnt <= cnt + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    -- one-pulse on rising edge of stable
    process(clk) begin
        if rising_edge(clk) then
            if rst = '1' then
                prev_stable <= '0';
                pulse <= '0';
            else
                pulse <= '0';
                if (prev_stable = '0') and (stable = '1') then
                    pulse <= '1';
                end if;
                prev_stable <= stable;
            end if;
        end if;
    end process;
end rtl;
