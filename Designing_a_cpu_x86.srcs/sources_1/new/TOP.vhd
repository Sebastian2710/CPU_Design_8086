library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity TOP is
    Port (
        clk     : in  STD_LOGIC;
        reset   : in  STD_LOGIC;
        halt    : out STD_LOGIC;

        -- DEBUG exports
        dbg_pc      : out STD_LOGIC_VECTOR(15 downto 0);
        dbg_ir      : out STD_LOGIC_VECTOR(15 downto 0);
        dbg_flags   : out STD_LOGIC_VECTOR(3 downto 0); -- {Z,N,C,V}
        dbg_state   : out STD_LOGIC;                    -- 0=FETCH, 1=EXECUTE

        -- DEBUG selects (from wrapper switches)
        dbg_reg_sel : in  STD_LOGIC_VECTOR(2 downto 0);
        dbg_reg_val : out STD_LOGIC_VECTOR(15 downto 0);

        dbg_mem_sel : in  STD_LOGIC_VECTOR(15 downto 0);
        dbg_mem_val : out STD_LOGIC_VECTOR(15 downto 0)
    );
end TOP;


architecture arh of TOP is

    -- COMPONENTS (Same as before) --
    component PC is
        Port ( clk, reset, pc_load : in STD_LOGIC;
               pc_in : in STD_LOGIC_VECTOR(15 downto 0);
               pc_out : out STD_LOGIC_VECTOR(15 downto 0) );
    end component;

    component ALU is
        Port ( A, B : in STD_LOGIC_VECTOR(15 downto 0);
               alu_op : in STD_LOGIC_VECTOR(3 downto 0);
               result : out STD_LOGIC_VECTOR(15 downto 0);
               Z_next, N_next, C_next, V_next : out STD_LOGIC );
    end component;

    component RegisterFile is
        Port ( clk, reg_write : in STD_LOGIC;
               write_addr, rs_addr, rt_addr : in STD_LOGIC_VECTOR(2 downto 0);
               write_data : in STD_LOGIC_VECTOR(15 downto 0);
               rs_data, rt_data : out STD_LOGIC_VECTOR(15 downto 0);
               dbg_addr : in STD_LOGIC_VECTOR(2 downto 0);
               dbg_data : out STD_LOGIC_VECTOR(15 downto 0) );
    end component;


    component Decoder is
        Port ( instr : in STD_LOGIC_VECTOR(15 downto 0);
               opcode : out STD_LOGIC_VECTOR(4 downto 0);
               rs_addr, rt_addr : out STD_LOGIC_VECTOR(2 downto 0);
               imm8 : out STD_LOGIC_VECTOR(7 downto 0);
               alu_op : out STD_LOGIC_VECTOR(3 downto 0);
               alu_src, reg_write, mem_access, mem_write, branch, link, halt : out STD_LOGIC );
    end component;

    component RAM is
        Port ( clk : in STD_LOGIC;
               addr, data_in : in STD_LOGIC_VECTOR(15 downto 0);
               data_out : out STD_LOGIC_VECTOR(15 downto 0);
               we : in STD_LOGIC;
               dbg_addr : in STD_LOGIC_VECTOR(15 downto 0);
               dbg_data : out STD_LOGIC_VECTOR(15 downto 0) );
    end component;


    -- SIGNALS --
    type state_type is (FETCH, EXECUTE);
    signal state : state_type := FETCH;

    -- Instruction Register to hold instruction during Execution phase
    signal instr_reg    : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');

    -- Internal controls
    signal pc_current   : STD_LOGIC_VECTOR(15 downto 0);
    signal pc_next      : STD_LOGIC_VECTOR(15 downto 0);
    signal pc_plus_1    : STD_LOGIC_VECTOR(15 downto 0);
    signal pc_load      : STD_LOGIC; -- Controlled by FSM

    -- Decoder Inputs/Outputs
    signal instr_to_dec : STD_LOGIC_VECTOR(15 downto 0);
    signal opcode       : STD_LOGIC_VECTOR(4 downto 0);
    signal rs_addr, rt_addr, write_addr, rf_rs_addr : STD_LOGIC_VECTOR(2 downto 0);
    signal imm8         : STD_LOGIC_VECTOR(7 downto 0);
    signal alu_op       : STD_LOGIC_VECTOR(3 downto 0);
    signal alu_src, reg_write_dec, mem_access, mem_write_dec, branch, link, halt_dec : STD_LOGIC;
    
    -- Gated Control Signals (active only in EXECUTE)
    signal reg_write_safe : STD_LOGIC;
    signal mem_write_safe : STD_LOGIC;
    signal pc_load_safe   : STD_LOGIC;

    -- Data Paths
    signal rs_data, rt_data : STD_LOGIC_VECTOR(15 downto 0);
    signal alu_in_A, alu_in_B, alu_result : STD_LOGIC_VECTOR(15 downto 0);
    signal flag_Z, flag_N, flag_C, flag_V : STD_LOGIC;
    signal Z_raw, N_raw, C_raw, V_raw : STD_LOGIC;
    signal flags_en : STD_LOGIC;

    signal imm_sext, imm_zext, imm_used : STD_LOGIC_VECTOR(15 downto 0);

    
    -- Memory
    signal mem_addr     : STD_LOGIC_VECTOR(15 downto 0);
    signal mem_data_in  : STD_LOGIC_VECTOR(15 downto 0);
    signal mem_data_out : STD_LOGIC_VECTOR(15 downto 0);
    signal write_data   : STD_LOGIC_VECTOR(15 downto 0);

    signal branch_target : STD_LOGIC_VECTOR(15 downto 0);
    signal take_branch   : STD_LOGIC;
    
    signal rf_dbg_data  : STD_LOGIC_VECTOR(15 downto 0);
    signal ram_dbg_data : STD_LOGIC_VECTOR(15 downto 0);

begin

    ----------------------------------------------------------------
    -- FSM: FETCH -> EXECUTE -> FETCH
    ----------------------------------------------------------------
    process(clk, reset)
    begin
        if reset = '1' then
            state <= FETCH;
            instr_reg <= (others => '0');
        elsif rising_edge(clk) then
            case state is
                when FETCH =>
                    -- At the end of FETCH, we have valid data from RAM (at PC address).
                    -- Latch it into IR and move to Execute.
                    instr_reg <= mem_data_out; 
                    state <= EXECUTE;
                    
                when EXECUTE =>
                    -- Execute finishes on this edge (RAM writes, Reg writes, PC updates).
                    -- If we are halted, stay here or loop. (Simple version: go back to fetch)
                    if halt_dec = '0' then
                        state <= FETCH;
                    end if;
            end case;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Memory Address Mux (Controlled by State)
    ----------------------------------------------------------------
    -- In FETCH: Address is PC.
    -- In EXECUTE: Address is rt_data (if Load/Store), otherwise don't care.
    mem_addr <= pc_current when state = FETCH else
                rt_data    when (state = EXECUTE and mem_access = '1') else
                pc_current; 

    mem_data_in <= rs_data;

    -- "Safe" Write Enable: Only allow RAM writes during EXECUTE state
    mem_write_safe <= mem_write_dec when state = EXECUTE else '0';

    U_RAM : RAM
    port map (
        clk      => clk,
        addr     => mem_addr,
        data_in  => mem_data_in,
        data_out => mem_data_out,
        we       => mem_write_safe,

        dbg_addr => dbg_mem_sel,
        dbg_data => ram_dbg_data
    );


    ----------------------------------------------------------------
    -- Decoder Logic
    ----------------------------------------------------------------
    -- In FETCH, we don't care what decoder sees (outputs are gated).
    -- In EXECUTE, decoder sees the latched Instruction Register.
    instr_to_dec <= instr_reg; 

    U_DEC : Decoder
        port map (
            instr       => instr_to_dec,
            opcode      => opcode,
            rs_addr     => rs_addr,
            rt_addr     => rt_addr,
            imm8        => imm8,
            alu_op      => alu_op,
            alu_src     => alu_src,
            reg_write   => reg_write_dec,
            mem_access  => mem_access,
            mem_write   => mem_write_dec,
            branch      => branch,
            link        => link,
            halt        => halt_dec
        );

    ----------------------------------------------------------------
    -- Flag update enable (only for flag-setting instructions)
    ----------------------------------------------------------------
    process(opcode)
    begin
        flags_en <= '0';
        case opcode is
            when "00000" => flags_en <= '1'; -- ADD
            when "00001" => flags_en <= '1'; -- SUB
            when "00110" => flags_en <= '1'; -- INC
            when "00111" => flags_en <= '1'; -- NEG
            when "01000" => flags_en <= '1'; -- CMP
            when others  => flags_en <= '0';
        end case;
    end process;

    ----------------------------------------------------------------
    -- PC Logic
    ----------------------------------------------------------------
    -- "Safe" PC Load: Only update PC at the end of EXECUTE cycle
    pc_load_safe <= '1' when (state = EXECUTE and halt_dec = '0') else '0';

    U_PC : PC
        port map (
            clk     => clk,
            reset   => reset,
            pc_load => pc_load_safe,
            pc_in   => pc_next,
            pc_out  => pc_current
        );

    pc_plus_1 <= std_logic_vector(unsigned(pc_current) + 1);

    -- Calculate Next PC (Combinational)
    process(pc_current, pc_plus_1, branch, opcode, take_branch, 
            branch_target, rs_data, imm_used)
    begin
        pc_next <= pc_plus_1;
        if branch = '1' then
            case opcode is
                when "10001" => pc_next <= std_logic_vector(signed(pc_current) + signed(imm_used)); -- CALL
                when "10010" => pc_next <= rs_data; -- RET
                when others =>
                    if take_branch = '1' then
                        pc_next <= branch_target;
                    end if;
            end case;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Register File & ALU (Standard)
    ----------------------------------------------------------------
    -- Writeback Mux
    write_addr <= "111" when link = '1' else rs_addr;
    
    -- Mux for Write Data
    -- Note: mem_data_out is used here. In EXECUTE state, mem_addr is rt_data.
    -- RAM is async read, so mem_data_out holds the value at [rt_data] during EXECUTE.
    write_data <= pc_plus_1    when link = '1'
             else mem_data_out when (mem_access = '1' and mem_write_dec = '0')
             else alu_result;

    rf_rs_addr <= "111" when opcode = "10010" else rs_addr;

    -- "Safe" Reg Write: Only write to registers during EXECUTE
    reg_write_safe <= reg_write_dec when state = EXECUTE else '0';

    U_RF : RegisterFile
    port map (
        clk        => clk,
        reg_write  => reg_write_safe,
        write_addr => write_addr,
        write_data => write_data,
        rs_addr    => rf_rs_addr,
        rt_addr    => rt_addr,
        rs_data    => rs_data,
        rt_data    => rt_data,

        dbg_addr   => dbg_reg_sel,
        dbg_data   => rf_dbg_data
    );


    imm_sext <= (15 downto 8 => imm8(7)) & imm8;
    imm_zext <= (15 downto 8 => '0') & imm8;
    
    imm_used <= imm_zext when opcode = "01010" else imm_sext; -- ANDI
    
    alu_in_A <= rs_data;
    alu_in_B <= rt_data when alu_src = '0' else imm_used;
    
    U_ALU : ALU
        port map (
            A => alu_in_A, B => alu_in_B, alu_op => alu_op,
            result => alu_result,
            Z_next => Z_raw, N_next => N_raw, C_next => C_raw, V_next => V_raw
        );
    ----------------------------------------------------------------
    -- Flag registers (latch flags at end of EXECUTE)
    ----------------------------------------------------------------
    process(clk, reset)
    begin
        if reset = '1' then
            flag_Z <= '0';
            flag_N <= '0';
            flag_C <= '0';
            flag_V <= '0';
        elsif rising_edge(clk) then
            if state = EXECUTE and flags_en = '1' then
                flag_Z <= Z_raw;
                flag_N <= N_raw;
                flag_C <= C_raw;
                flag_V <= V_raw;
            end if;
        end if;
    end process;
    
    branch_target <= std_logic_vector(signed(pc_current) + signed(imm_used));

    process(branch, opcode, flag_Z, flag_N, flag_V)
    begin
        take_branch <= '0';
        if branch = '1' then
            case opcode is
                when "01101" => if flag_Z = '0' then take_branch <= '1'; end if;
                when "01110" => if (flag_N xor flag_V) = '0' then take_branch <= '1'; end if;
                when "01111" => if (flag_Z = '1') or ((flag_N xor flag_V) = '1') then take_branch <= '1'; end if;
                when "10000" => take_branch <= '1';
                when others => null;
            end case;
        end if;
    end process;

    halt <= halt_dec;
    dbg_pc    <= pc_current;
    dbg_ir    <= instr_reg;
    dbg_flags <= flag_Z & flag_N & flag_C & flag_V;
    dbg_state <= '1' when state = EXECUTE else '0';
    
    dbg_reg_val <= rf_dbg_data;
    dbg_mem_val <= ram_dbg_data;

end architecture;