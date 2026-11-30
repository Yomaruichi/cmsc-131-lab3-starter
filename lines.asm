;
; lines.asm - index_lines, a file buffer to a list of lines. Callable from C.
;
; The contract, from driver.c:
;
;       int max                     [ebp+20]
;       struct line *out            [ebp+16]
;       int len                     [ebp+12]
;       char *buf                   [ebp+8]
;
;       struct line { int offset; int length; };
;
; Fill out with one entry per line and return the number of entries
; written. The capacity is a hard limit: stop when out is full and return
; what you wrote. max == 0 writes nothing and returns 0.
;
; Requirements from the manual:
;
;   * A line's length EXCLUDES its trailing newline.
;   * A file with no trailing newline still indexes its last line.
;   * An empty file (len == 0) has zero lines.
;   * Preserve ebx, esi, edi, and ebp. Return the count in eax.
;   * No calls into the C standard library.
;
; The manual calls this "buffer to line index". Walk the buffer, find the
; newlines yourself, and record where each line starts and how long it
; is. The driver reads the file into one buffer and uses your index to
; treat it as a list of lines.
;

; Windows C puts a leading underscore on every exported name. Linux C does
; not. The Makefile passes -d ELF_TYPE on Linux. This block then respells
; the names below to match. asm_io.inc does the same for _asm_main in the
; bootcamp blocks. Leave this block alone.
%ifdef ELF_TYPE
  %define _index_lines index_lines
  section .note.GNU-stack noalloc noexec nowrite progbits
%endif

segment .text
        global  _index_lines

_index_lines:
        enter   0,0
        push    ebx
        push    esi
        push    edi

        xor     eax, eax                ; number of entries written
        cmp     dword [ebp+20], 0
        jle     .done

        mov     esi, [ebp+8]            ; input buffer
        mov     edi, [ebp+16]           ; output array
        xor     edx, edx                ; next unread byte offset

.next_line:
        cmp     edx, [ebp+12]
        jge     .done
        mov     ebx, edx                ; start of this line
        xor     ecx, ecx                ; length excluding LF

.scan:
        inc     edx
        cmp     byte [esi+edx-1], 0x0A
        je      .store_line
        inc     ecx
        cmp     edx, [ebp+12]
        jl      .scan

.store_line:
        mov     [edi+eax*8], ebx        ; struct line.offset
        mov     [edi+eax*8+4], ecx      ; struct line.length
        inc     eax
        cmp     eax, [ebp+20]
        jl      .next_line

.done:
        pop     edi
        pop     esi
        pop     ebx
        leave
        ret
