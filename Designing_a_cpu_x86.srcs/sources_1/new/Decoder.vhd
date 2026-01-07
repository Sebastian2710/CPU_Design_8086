library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity Decoder is
    Port (
        instr       : in  STD_LOGIC_VECTOR(15 downto 0);

        -- extracted fields
        opcode      : out STD_LOGIC_VECTOR(4 downto 0);
        rs_addr     : out STD_LOGIC_VECTOR(2 downto 0);  -- bits 10..8 (Rd / first operand)
        rt_addr     : out STD_LOGIC_VECTOR(2 downto 0);  -- bits 7..5  (Rs / second operand)
        imm8        : out STD_LOGIC_VECTOR(7 downto 0);  -- bits 7..0  (I-type immediate)

        -- control signals
        alu_op      : out STD_LOGIC_VECTOR(3 downto 0);  -- ALU operation select
        alu_src     : out STD_LOGIC;        -- 0 = reg (rt_data), 1 = imm (signext(imm8))
        reg_write   : out STD_LOGIC;        -- write back to register file
        mem_access  : out STD_LOGIC;        -- LOAD or STORE
        mem_write   : out STD_LOGIC;        -- STORE = 1 (write enable)
        branch      : out STD_LOGIC;        -- branch/jump/CALL/RET
        link        : out STD_LOGIC;        -- CALL uses link register (R7)
        halt        : out STD_LOGIC         -- HALT = 1
    );
end Decoder;

architecture Behavioral of Decoder is
    signal opcode_temp : std_logic_vector(4 downto 0) := "00000";
begin

    ------------------------------------------------------------------
    -- Field extraction (purely combinational)
    ------------------------------------------------------------------
    opcode_temp <= instr(15 downto 11);
    rs_addr     <= instr(10 downto 8);  -- "Rd" / first operand
    rt_addr     <= instr(7  downto 5);  -- "Rs" / second operand
    imm8        <= instr(7  downto 0);

    ------------------------------------------------------------------
    -- Control signal generation
    ------------------------------------------------------------------
    process(opcode_temp)
    begin
        -- defaults (safe)
        alu_op     <= "0000";  -- NOP in ALU
        alu_src    <= '0';
        reg_write  <= '0';
        mem_access <= '0';
        mem_write  <= '0';
        branch     <= '0';
        link       <= '0';
        halt       <= '0';

        case opcode_temp is

            ------------------------------------------------------------------
            -- R-type ALU operations (reg-reg)
            -- opcode map:
            -- 00000 ADD, 00001 SUB, 00010 AND, 00011 OR, 00100 XOR,
            -- 00101 MOV, 00110 INC, 00111 NEG, 01000 CMP
            ------------------------------------------------------------------
            when "00000" =>  -- ADD Rd, Rs
                alu_op    <= "0001";  -- ADD
                reg_write <= '1';

            when "00001" =>  -- SUB Rd, Rs
                alu_op    <= "0010";  -- SUB
                reg_write <= '1';

            when "00010" =>  -- AND Rd, Rs
                alu_op    <= "0011";  -- AND
                reg_write <= '1';

            when "00011" =>  -- OR Rd, Rs
                alu_op    <= "0100";  -- OR
                reg_write <= '1';

            when "00100" =>  -- XOR Rd, Rs
                alu_op    <= "0101";  -- XOR
                reg_write <= '1';

            when "00101" =>  -- MOV Rd, Rs
                alu_op    <= "0110";  -- MOV (result = B = rt_data)
                reg_write <= '1';

            when "00110" =>  -- INC Rd
                alu_op    <= "0111";  -- INC (A + 1)
                reg_write <= '1';

            when "00111" =>  -- NEG Rd
                alu_op    <= "1000";  -- NEG (-A)
                reg_write <= '1';

            when "01000" =>  -- CMP Rd, Rs (flags only)
                alu_op    <= "1001";  -- CMP (A - B, no write-back)
                -- reg_write remains '0'


            ------------------------------------------------------------------
            -- I-type ALU operations (reg-imm)
            -- LOADI Rd, imm8  (sign-extended in TOP, MOV-like)
            -- ANDI  Rd, imm8  (mask on Rd)
            ------------------------------------------------------------------
            when "01001" =>  -- LOADI Rd, imm8
                alu_op    <= "0110";  -- MOV: result = B (imm)
                alu_src   <= '1';
                reg_write <= '1';

            when "01010" =>  -- ANDI Rd, imm8
                alu_op    <= "0011";  -- AND
                alu_src   <= '1';
                reg_write <= '1';


            ------------------------------------------------------------------
            -- Memory operations
            -- LOAD  Rd, [Rs]   (Rd = mem[Rs])
            -- STORE [Rs], Rd   (mem[Rs] = Rd)
            ------------------------------------------------------------------
            when "01011" =>  -- LOAD
                mem_access <= '1';
                reg_write  <= '1';   -- write loaded value into Rd

            when "01100" =>  -- STORE
                mem_access <= '1';
                mem_write  <= '1';   -- write enable
                -- no reg_write


            ------------------------------------------------------------------
            -- Branch / jump (PC-relative with signed imm8)
            -- JNZ, JGE, JLE, JMP
            ------------------------------------------------------------------
            when "01101" =>  -- JNZ
                branch <= '1';

            when "01110" =>  -- JGE
                branch <= '1';

            when "01111" =>  -- JLE
                branch <= '1';

            when "10000" =>  -- JMP (unconditional)
                branch <= '1';


            ------------------------------------------------------------------
            -- CALL / RET
            ------------------------------------------------------------------
            when "10001" =>  -- CALL (PC-relative, link in R7)
                branch <= '1';
                link   <= '1';   -- TOP will write PC+1 into R7
                reg_write <= '1';

            when "10010" =>  -- RET (PC = R7)
                branch <= '1';


            ------------------------------------------------------------------
            -- HALT
            ------------------------------------------------------------------
            when "11111" =>  -- HALT
                halt <= '1';
                -- all other controls remain 0, TOP will stop PC update


            ------------------------------------------------------------------
            -- Default
            ------------------------------------------------------------------
            when others =>
                -- keep safe defaults (NOP)
                null;
        end case;

    end process;

    opcode <= opcode_temp;

end Behavioral;
