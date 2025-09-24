-- cpu.vhd: Simple 8-bit CPU (BrainFuck interpreter)
-- Copyright (C) 2023 Brno University of Technology,
--                    Faculty of Information Technology
-- Author(s): Martin Kandera <xkande00>
--
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_arith.all;
use ieee.std_logic_unsigned.all;

-- ----------------------------------------------------------------------------
--                        Entity declaration
-- ----------------------------------------------------------------------------
entity cpu is
 port (
   CLK   : in std_logic;  -- hodinovy signal
   RESET : in std_logic;  -- asynchronni reset procesoru
   EN    : in std_logic;  -- povoleni cinnosti procesoru
 
   -- synchronni pamet RAM
   DATA_ADDR  : out std_logic_vector(12 downto 0); -- adresa do pameti
   DATA_WDATA : out std_logic_vector(7 downto 0); -- mem[DATA_ADDR] <- DATA_WDATA pokud DATA_EN='1'
   DATA_RDATA : in std_logic_vector(7 downto 0);  -- DATA_RDATA <- ram[DATA_ADDR] pokud DATA_EN='1'
   DATA_RDWR  : out std_logic;                    -- cteni (0) / zapis (1)
   DATA_EN    : out std_logic;                    -- povoleni cinnosti
   
   -- vstupni port
   IN_DATA   : in std_logic_vector(7 downto 0);   -- IN_DATA <- stav klavesnice pokud IN_VLD='1' a IN_REQ='1'
   IN_VLD    : in std_logic;                      -- data platna
   IN_REQ    : out std_logic;                     -- pozadavek na vstup data
   
   -- vystupni port
   OUT_DATA : out  std_logic_vector(7 downto 0);  -- zapisovana data
   OUT_BUSY : in std_logic;                       -- LCD je zaneprazdnen (1), nelze zapisovat
   OUT_WE   : out std_logic;                      -- LCD <- OUT_DATA pokud OUT_WE='1' a OUT_BUSY='0'

   -- stavove signaly
   READY    : out std_logic;                      -- hodnota 1 znamena, ze byl procesor inicializovan a zacina vykonavat program
   DONE     : out std_logic                       -- hodnota 1 znamena, ze procesor ukoncil vykonavani programu (narazil na instrukci halt)
 );
end cpu;


-- ----------------------------------------------------------------------------
--                      Architecture declaration
-- ----------------------------------------------------------------------------
architecture behavioral of cpu is

-- PC
    signal pc_reg       :std_logic_vector(11 downto 0);
    signal pc_inc       :std_logic;
    signal pc_dec       :std_logic;

-- PTR
    signal ptr_reg       :std_logic_vector(11 downto 0);
    signal ptr_inc       :std_logic;
    signal ptr_dec       :std_logic;

-- MXs
    signal MX1       :std_logic; --(0,1)
    signal MX2       :std_logic_vector(1 downto 0);

-- FSM
    type fsm_state is (s_init, s_init_ex, s_fetch, s_decode,
                    s_inc_ptr, s_dec_ptr,
                    s_val_inc, s_val_inc_1, s_val_inc_2, s_val_inc_3,
                    s_val_dec, s_val_dec_1, s_val_dec_2, s_val_dec_3,
                    s_print, s_print_1, s_store, s_store_1,
                    s_while_l_1, s_while_l_2, s_while_l_3, -- s_while_l_4, s_while_l_5,
                    s_while_r_1, s_while_r_2, s_while_r_3, -- s_while_r_4, s_while_r_5,
                    s_while_break_1, s_while_break_3, --s_while_break_3,
                    s_halt, s_else);

    signal c_state : fsm_state;
    signal next_state : fsm_state;

-- CNT


begin
-- PC
pc_process: process (CLK, RESET)
begin
    if (RESET='1') then
        pc_reg <= (others=>'0');
    elsif rising_edge(CLK) then
        if (pc_inc='1') then
            pc_reg <= pc_reg + 1;
        elsif (pc_dec='1') then
            pc_reg <= pc_reg - 1;
        end if;
    end if;
end process;


-- PTR
ptr_process: process (CLK, RESET)
begin
    if (RESET='1') then
        ptr_reg <= (others=>'0');
    elsif rising_edge(CLK) then
        if (ptr_inc='1') then
            ptr_reg <= ptr_reg + 1;
        elsif (ptr_dec='1') then
            ptr_reg <= ptr_reg - 1;
        end if;
    end if;
end process;


-- MX1
mx1_process: process (ptr_reg, pc_reg, MX1)
begin
    case MX1 is
        when '0'    => DATA_ADDR <= '0' & ptr_reg;
        when '1'    => DATA_ADDR <= '0' & pc_reg;
        when others => DATA_ADDR <= "0000000000000";
    end case;
end process;


-- MX2
mx2_process: process (IN_DATA, DATA_RDATA, MX2)
begin
    case MX2 is
        when "00"    => DATA_WDATA <= IN_DATA;
        when "01"    => DATA_WDATA <= DATA_RDATA - 1;
        when "10"    => DATA_WDATA <= DATA_RDATA + 1;
        when others  => DATA_WDATA <= "00000000";
    end case;
end process;
    

--CNT




state_process: process (RESET, CLK, EN)
begin
    if (RESET='1') then
        c_state <= s_init;
    elsif rising_edge(CLK) then
        if (EN='1') then
            c_state <= next_state;
        end if;
    end if;
end process;


next_state_process: process (c_state, IN_VLD, OUT_BUSY, DATA_RDATA)
begin
-- init
    ptr_inc   <= '0';
    ptr_dec   <= '0';
    pc_inc    <= '0';
    pc_dec    <= '0';

    MX1   <= '0';
    MX2   <= "11";

    DATA_RDWR <= '0';
    DATA_EN   <= '1';

    OUT_DATA  <= X"00";
    OUT_WE    <= '0';

    IN_REQ    <= '0';

    READY     <= '0';
    DONE      <= '0';

    case c_state is
    -- idle
        when s_init =>
            case DATA_RDATA is
                when X"40" =>
                    --ptr_inc <= '1';
                    next_state <= s_init_ex;

                when others =>
                    next_state <= s_init;
                    MX1 <= '0';
                    ptr_inc <= '1';
                    DATA_EN <= '1';
            end case;

        when s_init_ex =>
            READY <= '1';
            next_state <= s_fetch;

        when s_fetch =>
            next_state <= s_decode;
            READY <= '1';
            MX1 <= '1';
            DATA_EN <= '1';

        when s_decode =>
            DATA_EN <= '0';
            case DATA_RDATA is
                when X"2B"  =>  next_state <= s_val_inc;
                when X"2D"  =>  next_state <= s_val_dec;
                when X"3E"  =>  next_state <= s_inc_ptr;
                when X"3C"  =>  next_state <= s_dec_ptr;
                when X"2E"  =>  next_state <= s_print;
                when X"2C"  =>  next_state <= s_store;
                when X"5B"  =>  next_state <= s_while_l_1;
                when X"5D"  =>  next_state <= s_while_r_1;
                when X"7E"  =>  next_state <= s_while_break_1;
                when X"40"  =>  next_state <= s_halt;
                when others =>  next_state <= s_else;
            end case;

        when s_while_break_1 =>
            next_state <= s_while_break_3;
            DATA_EN <= '1';
            DATA_RDWR <= '0';
            MX1 <= '1';


        when s_while_break_3 =>
            if DATA_RDATA = x"5D" then
                next_state <= s_decode;
                DATA_EN <= '1';
                DATA_RDWR <= '0';
                pc_inc <= '1';
                MX1 <= '1';
            else
                next_state <= s_while_break_3;
                DATA_EN <= '1';
                DATA_RDWR <= '0';
                MX1 <= '1';
                pc_inc <= '1';
            end if;


        --while---------------
            when s_while_l_1 =>
                next_state <= s_while_l_2;

                DATA_RDWR <= '0';
                DATA_EN <= '1';
                MX1 <= '0';

            when s_while_l_2 =>
                if DATA_RDATA = x"00" then
                    next_state <= s_while_l_3;
                    pc_inc <= '1';
                    DATA_EN <= '1';
                    DATA_RDWR <= '0';
                    MX1 <= '1';
                else
                    next_state <= s_fetch;
                    pc_inc <= '1';
                end if;

            when s_while_l_3 =>
                case DATA_RDATA is
                    when x"5D" =>
                        next_state <= s_fetch;
                        pc_inc <= '1';
                    when others =>
                        next_state <= s_while_l_3;
                        DATA_EN <= '1';
                        DATA_RDWR <= '0';
                        pc_inc <= '1';
                        MX1 <= '1';
                end case;

            when s_while_r_1 =>
                next_state <= s_while_r_2;

                DATA_RDWR <= '0';
                DATA_EN <= '1';
                MX1 <= '0';

            when s_while_r_2 =>
                if DATA_RDATA = x"00" then
                    next_state <= s_fetch;
                    pc_inc <= '1';
                else
                    next_state <= s_while_r_3;
                    DATA_EN <= '1';
                    DATA_RDWR <= '0';
                    pc_dec <= '1';
                    MX1 <= '1';

                end if;

            when s_while_r_3 =>
                case DATA_RDATA is
                    when x"5B" =>
                        next_state <= s_fetch;
                        pc_inc <= '1';
                    when others =>
                        next_state <= s_while_r_3;
                        DATA_EN <= '1';
                        DATA_RDWR <= '0';
                        pc_dec <= '1';
                        MX1 <= '1';
                end case;
        --while---------------

        when s_inc_ptr =>
            next_state <= s_fetch;
            pc_inc <= '1';
            ptr_inc <= '1';


        when s_dec_ptr =>
            next_state <= s_fetch;
            pc_inc <= '1';
            ptr_dec <= '1';

        --val inc-------------
            when s_val_inc =>
                MX1 <= '0';
                next_state <= s_val_inc_1;

            when s_val_inc_1 =>
                DATA_RDWR <= '0';
                MX2 <= "10";
                next_state <= s_val_inc_2;

            when s_val_inc_2 =>
                MX1 <= '0';
                MX2 <= "10";
                DATA_RDWR <= '1';
                next_state <= s_val_inc_3;

            when s_val_inc_3 =>
                pc_inc <= '1';
                DATA_EN <= '0';
                next_state <= s_fetch;
        --val inc-------------

        --val dec-------------
            when s_val_dec =>
                MX1 <= '0';
                next_state <= s_val_dec_1;

            when s_val_dec_1 =>
                DATA_RDWR <= '0';
                MX2 <= "01";
                next_state <= s_val_dec_2;

            when s_val_dec_2 =>
                MX1 <= '0';
                MX2 <= "01";
                DATA_RDWR <= '1';
                next_state <= s_val_dec_3;

            when s_val_dec_3 =>
                pc_inc <= '1';
                DATA_EN <= '0';
                next_state <= s_fetch;
        --val dec-------------

        --print---------------
            when s_print =>
                if OUT_BUSY = '1' then
                    next_state <= s_print;
                else
                    next_state <= s_print_1;
                    DATA_EN <= '1';
                end if;

            when s_print_1 =>
                if OUT_BUSY = '1' then
                    next_state <= s_print_1;
                else
                    next_state <= s_fetch;
                    OUT_WE <= '1';
                    OUT_DATA <= DATA_RDATA;
                    pc_inc <= '1';
                end if;
        --print---------------


        --store---------------
            when s_store =>
                IN_REQ <= '1';
                if IN_VLD = '1' then
                    next_state <= s_store_1;
                else
                    next_state <= s_store;
                end if;

            when s_store_1 =>
                next_state <= s_fetch;
                DATA_EN <= '1';
                pc_inc <= '1';
                MX1 <= '0';
                MX2 <= "00";
                DATA_RDWR <= '1';
        --store---------------





        when s_halt =>
            next_state <= s_halt;
            READY <= '1';
            DONE <= '1';

        when s_else =>
            next_state <= s_fetch;
            READY <= '1';
            pc_inc <= '1';
            MX1 <= '1';

    end case;

end process;


 -- pri tvorbe kodu reflektujte rady ze cviceni INP, zejmena mejte na pameti, ze 
 --   - nelze z vice procesu ovladat stejny signal,
 --   - je vhodne mit jeden proces pro popis jedne hardwarove komponenty, protoze pak
 --      - u synchronnich komponent obsahuje sensitivity list pouze CLK a RESET a 
 --      - u kombinacnich komponent obsahuje sensitivity list vsechny ctene signaly. 

end behavioral;

