;
; args.asm - parse_args, the command line to a flag set, a pattern, and a
; file name. Callable from C.
;
; The contract, from driver.c:
;
;       struct args *out            [ebp+16]
;       char **argv                 [ebp+12]
;       int argc                    [ebp+8]
;
;       int parse_args(int argc, char **argv, struct args *out)
;
;       struct args { int flags; char *pattern; char *path; };
;                     +0         +4             +8
;
;       FLAG_N = 1, FLAG_C = 2, FLAG_V = 4, FLAG_I = 8, FLAG_W = 16
;
; Fill out and return 0. Return -1 when the pattern or the file is missing,
; or when a third positional token appears. Return the offending character,
; as a positive number, on an unknown flag. The driver prints it.
;
; Requirements from the manual:
;
;   * A token whose first byte is '-' and whose second byte is not NUL is a
;     flag group, wherever it appears. -nvi is -n -v -i. "-" alone is not a
;     flag group.
;   * Every other token is positional. The first is the pattern, the second
;     is the file.
;   * Keep the flag characters in a table, in bit order, and find each one
;     with scasb. The bit is 1 shifted left by the table index. A chain of
;     cmp/je is the structure the rubric marks down.
;   * Set cld explicitly. scasb honours the direction flag.
;   * Preserve ebx, esi, edi, and ebp. Return in eax.
;   * No calls into the C standard library.
;

; Windows C puts a leading underscore on every exported name. Linux C does
; not. The Makefile passes -d ELF_TYPE on Linux. This block then respells
; the names below to match. asm_io.inc does the same for _asm_main in the
; bootcamp blocks. Leave this block alone.
%ifdef ELF_TYPE
  %define _parse_args parse_args
  section .note.GNU-stack noalloc noexec nowrite progbits
%endif

segment .data
; The flag characters in bit order: index 0 is FLAG_N = 1, index 4 is
; FLAG_W = 16. A flag's bit is 1 shifted left by its index here.
flag_table      db      "ncviw"
FLAG_COUNT      equ     $ - flag_table

segment .text
        global  _parse_args

_parse_args:
        enter   4,0                     ; [ebp-4] holds the return value
        pusha                           ;   because popa restores eax
        cld                             ; scasb walks forward

        mov     ebx, [ebp+16]           ; ebx = out
        mov     dword [ebx], 0          ; out->flags = 0
        mov     dword [ebx+4], 0        ; out->pattern = NULL
        mov     dword [ebx+8], 0        ; out->path = NULL

        mov     edx, 1                  ; edx = token index, skip argv[0]

next_token:
        cmp     edx, [ebp+8]            ; signed: argc is a full int
        jge     tokens_done
        mov     eax, [ebp+12]           ; eax = argv
        mov     esi, [eax+edx*4]        ; esi = argv[edx]

        ; A flag group is '-' followed by something. "-" alone is a
        ; positional, so the second byte decides.
        cmp     byte [esi], '-'
        jne     positional
        cmp     byte [esi+1], 0
        je      positional
        inc     esi                     ; step past the dash

next_flag:
        movzx   eax, byte [esi]         ; zero-extend: 0xFF returns 255
        test    eax, eax
        jz      token_done              ; end of the group

        mov     edi, flag_table
        mov     ecx, FLAG_COUNT
        repne   scasb                   ; look for al in the table
        jne     unknown_flag            ; ran out of table, no hit

        ; scasb decremented ecx once per byte it looked at, the hit
        ; included, so index = FLAG_COUNT - 1 - ecx.
        mov     eax, FLAG_COUNT - 1
        sub     eax, ecx
        mov     ecx, eax                ; shl takes its count in cl
        mov     eax, 1
        shl     eax, cl                 ; eax = 1 << index
        or      [ebx], eax              ; repeats just set the bit again

        inc     esi
        jmp     next_flag

unknown_flag:
        mov     [ebp-4], eax            ; scasb leaves eax alone
        jmp     finish

positional:
        cmp     dword [ebx+4], 0
        jne     try_path
        mov     [ebx+4], esi            ; first positional is the pattern
        jmp     token_done
try_path:
        cmp     dword [ebx+8], 0
        jne     too_many
        mov     [ebx+8], esi            ; second positional is the file
        jmp     token_done
too_many:
        mov     dword [ebp-4], -1       ; a third positional
        jmp     finish

token_done:
        inc     edx
        jmp     next_token

tokens_done:
        mov     dword [ebp-4], -1       ; missing pattern or file
        cmp     dword [ebx+4], 0
        je      finish
        cmp     dword [ebx+8], 0
        je      finish
        mov     dword [ebp-4], 0

finish:
        popa
        mov     eax, [ebp-4]
        leave
        ret
