; Autor reseni: Martin Kandera, xkande00
; Pocet cyklu k serazeni puvodniho retezce: 3932
; Pocet cyklu razeni sestupne serazeneho retezce: 3980
; Pocet cyklu razeni vzestupne serazeneho retezce: 3835
; Pocet cyklu razeni retezce s vasim loginem: 822
; Implementovany radici algoritmus: Bubble sort
; ------------------------------------------------

; DATA SEGMENT
                .data
; login:          .asciiz "vitejte-v-inp-2023"    ; puvodni uvitaci retezec
; login:          .asciiz "vvttpnjiiee3220---"  ; sestupne serazeny retezec
; login:          .asciiz "---0223eeiijnpttvv"  ; vzestupne serazeny retezec
 login:          .asciiz "xkande00"            ; SEM DOPLNTE VLASTNI LOGIN
                                                ; A POUZE S TIMTO ODEVZDEJTE

params_sys5:    .space  8   ; misto pro ulozeni adresy pocatku
                            ; retezce pro vypis pomoci syscall 5
                            ; (viz nize - "funkce" print_string)

; CODE SEGMENT
                .text
main:
    ; r0 - konstanta 0
    ; r4 - adresa retezce
    ; r6 - loop index i
    ; r7 - loop index j
    ; r8 - delka retezce
    ; r12 - register pro ulozeni adresi znaku j
    ; r13 - register pro ulozeni adresi znaku j1+1
    ; r14 - param_sys5 - print_string
    ; r16 - register pro ulozeni znaku i
    ; r17 - register pro ulozeni znaku i+1
    ; r18 - register pre dočasné uložení hodnoty j
    ; r19 - register pre dočasné uložení hodnoty j+1
    ; r20 - register vysledku porovnania vp swape


    daddi   r4, r0, login    ; adresa retezce do r4
    daddi   r8, r0, 0        ; delka retezce = 0
    jal     length           ; zjisteni delky retezce

length: ; zjisteni delky retezce
    dadd    r12, r4, r8      ; r12 = adresa znaku i
    lb      r16, 0(r12)      ; r16 = znak i
    beqz    r16, continue    ; pokud je znak i = 0, konec cyklu
    daddi   r8, r8, 1        ; delka retezce + 1
    j       length           ; zjisteni delky retezce

continue:
    daddi   r6, r8, 0       ; i = delka retezce


loop_i:
    daddi   r6, r6, -1       ; i = i - 1
    daddi   r7, r0, 0        ; j = 0
    beqz    r6, out          ; pokud je i = 0, konec cyklu

loop_j:
    beq     r7, r6, loop_i   ; pokud je j = i, konec cyklu
    jal     swap
    daddi   r7, r7, 1        ; j = j + 1
    j       loop_j

out:
    ;jal       swap
    ;daddi   r4, r0, login      ; adresa retezce do r4
    jal     print_string    ; print the sorted string
    syscall 0                ; halt

swap:
    dadd    r12, r4, r7      ; r12 = adresa znaku j
    lb      r16, 0(r12)      ; r16 = znak j
    daddi   r13, r12, 1      ; r13 = adresa znaku j+1
    lb      r17, 0(r13)      ; r17 = znak j+1
    slt     r9, r17, r16    ; pokud je znak j < znak j+1, r9 = 1
    beqz    r9, swap_end
    sb      r17, 0(r12)      ; znak j = znak j+1
    sb      r16, 0(r13)      ; znak j+1 = znak j
swap_end:
    jr      r31              ; return



print_string:   ; adresa retezce se ocekava v r4
                sw      r4, params_sys5(r0)
                daddi   r14, r0, params_sys5    ; adr pro syscall 5 musi do r14
                syscall 5   ; systemova procedura - vypis retezce na terminal
                jr      r31 ; return - r31 je urcen na return address
