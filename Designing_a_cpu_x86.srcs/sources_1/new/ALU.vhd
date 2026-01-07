library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity ALU is
    Port (
        A        : in  STD_LOGIC_VECTOR(15 downto 0);
        B        : in  STD_LOGIC_VECTOR(15 downto 0);
        alu_op   : in  STD_LOGIC_VECTOR(3 downto 0);

        result   : out STD_LOGIC_VECTOR(15 downto 0);
        Z_next   : out STD_LOGIC;
        N_next   : out STD_LOGIC;
        C_next   : out STD_LOGIC;
        V_next   : out STD_LOGIC
    );
end ALU;

architecture Behavioral of ALU is
    signal a_uns, b_uns : unsigned(15 downto 0);
    signal a_sig, b_sig : signed(15 downto 0);
    signal res_u        : unsigned(15 downto 0);
    signal res_s        : signed(15 downto 0);
    signal result_t     : std_logic_vector(15 downto 0) := (others => '0');
begin

    a_uns <= unsigned(A);
    b_uns <= unsigned(B);
    a_sig <= signed(A);
    b_sig <= signed(B);

    process(a_uns, b_uns, a_sig, b_sig, alu_op)
        variable tmp_u : unsigned(16 downto 0);
        variable tmp_s : signed(16 downto 0);
    begin
        -- defaults
        res_u <= (others => '0');
        C_next <= '0';
        V_next <= '0';

        case alu_op is

            --------------------------------------------------------------
            -- 0000 : NOP (result = 0)
            --------------------------------------------------------------
            when "0000" =>
                res_u <= (others => '0');


            --------------------------------------------------------------
            -- 0001 : ADD (A + B)
            --------------------------------------------------------------
            when "0001" =>
                tmp_u := ("0" & a_uns) + ("0" & b_uns);
                res_u <= tmp_u(15 downto 0);
                C_next     <= tmp_u(16);       -- carry

                tmp_s := ("0" & a_sig) + ("0" & b_sig);
                V_next     <= tmp_s(15) xor tmp_s(16);


            --------------------------------------------------------------
            -- 0010 : SUB (A - B)
            --------------------------------------------------------------
            when "0010" =>
                tmp_u := ("0" & a_uns) - ("0" & b_uns);
                res_u <= tmp_u(15 downto 0);
                C_next     <= tmp_u(16);       -- borrow

                tmp_s := ("0" & a_sig) - ("0" & b_sig);
                V_next     <= tmp_s(15) xor tmp_s(16);


            --------------------------------------------------------------
            -- 0011 : AND
            --------------------------------------------------------------
            when "0011" =>
                res_u <= a_uns and b_uns;


            --------------------------------------------------------------
            -- 0100 : OR
            --------------------------------------------------------------
            when "0100" =>
                res_u <= a_uns or b_uns;


            --------------------------------------------------------------
            -- 0101 : XOR
            --------------------------------------------------------------
            when "0101" =>
                res_u <= a_uns xor b_uns;


            --------------------------------------------------------------
            -- 0110 : MOV (result = B)
            --------------------------------------------------------------
            when "0110" =>
                res_u <= b_uns;


            --------------------------------------------------------------
            -- 0111 : INC (A + 1)
            --------------------------------------------------------------
            when "0111" =>
                tmp_u := ("0" & a_uns) + 1;
                res_u <= tmp_u(15 downto 0);
                C_next     <= tmp_u(16);

                tmp_s := ("0" & a_sig) + 1;
                V_next     <= tmp_s(15) xor tmp_s(16);


            --------------------------------------------------------------
            -- 1000 : NEG (-A)
            --------------------------------------------------------------
            when "1000" =>
                tmp_u := (others => '0');              -- initialize to 0
                tmp_u := tmp_u - ("0" & a_uns);
                res_u <= tmp_u(15 downto 0);
                C_next     <= tmp_u(16);
            
                tmp_s := (others => '0');
                tmp_s := tmp_s - ("0" & a_sig);
                V_next     <= tmp_s(15) xor tmp_s(16);

            --------------------------------------------------------------
            -- 1001 : CMP (A - B), FLAGS ONLY
            --------------------------------------------------------------
            when "1001" =>
                tmp_u := ("0" & a_uns) - ("0" & b_uns);
                res_u <= tmp_u(15 downto 0);   -- result ignored by TOP
                C_next     <= tmp_u(16);

                tmp_s := ("0" & a_sig) - ("0" & b_sig);
                V_next     <= tmp_s(15) xor tmp_s(16);


            --------------------------------------------------------------
            -- DEFAULT = NOP
            --------------------------------------------------------------
            when others =>
                res_u <= (others => '0');

        end case;
    end process;

    ----------------------------------------------------------------------
    -- Outputs
    ----------------------------------------------------------------------
    result_t <= std_logic_vector(res_u);
    result   <= result_t;

    Z_next <= '1' when res_u = 0 else '0';
    N_next <= result_t(15);

end Behavioral;
