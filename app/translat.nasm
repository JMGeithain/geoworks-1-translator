; SPDX-License-Identifier: MIT
; Translator - Woerterbuch Deutsch-Englisch / Englisch-Deutsch
; (English edition: assemble with ENGLISH defined, see build.sh)
; fuer GeoWorks Ensemble 1.2 (Kernel 1.28).
; 8086, NASM, SDK pcgeos-1-sdk-v2 (ensemble12 adapter). Menus, help window
; and icon are added by tools/postbuild.pl (built like GeoLosung).
;
; Data: TRANSLAT.DAT (made by umwandler/translator_umwandeln.py from the
; Ding / BEOLINGUS dictionary de-en.txt). Searched in GEOWORKS\DOCUMENT\
; TRANSLAT, GEOWORKS\DOCUMENT and GEOWORKS. Layout:
;   header 128 bytes: "GEOTRANS", version 1, page size 4096, text offset,
;     per direction (at 16 and 30): pages (word), index (dword),
;     first page (dword), keys (dword); source text at 64
;   index: 32 bytes per page = first key of the page
;   pages: records  len, key, dword text offset   (len 0 = end of page)
;   texts: German TAB English NUL
; Search: binary search in the index (last page whose first key is below
; the query), then read pages until the keys no longer start with it.
;
; Kernel calls used (the same as GeoLosung):
;   MemAlloc 0, MemFree 2, FileOpen 52, FileClose 54, FileRead 58,
;   FilePos 60, FilePushDir 73, FilePopDir 74, FileSetStandardPath 76,
;   GrCreateState 211, GrDestroyState 212, GrApplyTranslation 310,
;   GrDrawText 330, GrFillRect 336, GrSetAreaColor 355, GrSetTextColor 359,
;   GrSetTextStyle 362, GrSetFont 366, GrGetWinBounds 440,
;   GrBeginUpdate 446, GrEndUpdate 447, ObjCallSuperNoLock 489;
;   info dialog: GeodeGetResourceHandle 150, ObjMessage 169, GrDrawBitmap 326.
%include "ensemble12.inc"
%define PROCESS_CLASS 0x40

; ---- process DGROUP variables (0xA0..0xFF; the method table ends below) ----
%define V_BSEG    0xA0      ; work block (locked for the life of the app)
%define V_BHAN    0xA2
%define V_WIN     0xA4      ; last exposed window, 0 = closed
%define V_INIT    0xA6
%define V_FW      0xA8      ; window size
%define V_FH      0xAA
%define V_OX      0xAC      ; view origin (the GenView may scroll by itself)
%define V_OY      0xAE
%define V_FILE    0xB0      ; open TRANSLAT.DAT, 0 = none
%define V_DIR     0xB2      ; 0 Deutsch > Englisch, 1 Englisch > Deutsch
%define V_NRES    0xB4      ; number of results
%define V_MORE    0xB6      ; 1 = there are more results than shown
%define V_RESEND  0xB8      ; end of the results in the work block
%define V_NP      0xBA      ; pages of the current direction
%define V_QLEN    0xBC      ; length of the folded query
%define V_INFO    0xBE      ; 1 = info dialog open
%define V_MODE    0xC0      ; 0 search (the info page became a dialog)
%define V_SCR     0xC2      ; results scrolled up by n pixels
%define V_STATE   0xC4      ; 0 ok, 1 no TRANSLAT.DAT, 2 not a Translator file
%define V_CONTH   0xC6      ; height of the results at the last paint
%define V_ELEN    0xC8      ; number of typed characters
%define B_L       0xCA      ; 3D box scratch
%define B_T       0xCC
%define B_R       0xCE
%define B_B       0xD0
%define B_SUNK    0xD2
%define V_CY      0xD4      ; text cursor (window y of the next line)
%define V_SIZE    0xD6      ; font size of the current text
%define V_XL      0xD8      ; text column
%define V_XR      0xDA
%define V_ALIGN   0xDC      ; 0 left, 1 right
%define V_ACCL    0xDE      ; width accumulator (units of 1/1000 point)
%define V_ACCH    0xE0
%define V_LIML    0xE2      ; line width limit (same units)
%define V_LIMH    0xE4
%define V_LSP     0xE6      ; last space on the line
%define V_TEND    0xE8      ; end of the text being wrapped
%define V_LO      0xEA      ; binary search
%define V_HI      0xEC
%define V_P       0xEE      ; page being scanned
%define V_POS     0xF0      ; record in the page
%define V_TMP     0xF2
%define V_TMP2    0xF4
%define V_RLEN    0xF6      ; length of the text read
%define V_WTAB    0xF8      ; info dialog: Berkeley width table of the font size
%define V_STYLE   0xFE      ; text style of the current font (0x20 bold)

; ---- work block ----
%define PAGE      4096
%define K_HDR     0         ; file header (128)
%define K_PAGE    128       ; one page of keys
%define K_IBUF    4224      ; one index entry (32)
%define K_ENT     4256      ; typed text (raw GEOS characters)
%define ENT_MAX   30
%define K_Q       4288      ; folded query, NUL terminated (31)
%define QMAX      30
%define K_PATH    4320      ; file name (64)
%define K_MSG     4384      ; generated text (256)
%define K_POX     4640      ; view origin at the last full paint
%define K_POY     4642
%define K_COPIED  4644      ; 1 = "kopiert" shown in the tool bar
%define K_RY      4648      ; window y of each result at the last paint
%define MAXRES    60
%define K_OFFS    4776      ; text offset (dword) of each result
%define K_TXT     5024      ; one text read from the file
%define TXT_SZ    1024
%define K_RES     6048      ; results: head TAB translation NUL ...
%define RES_SZ    20000
%define K_SIZE    (K_RES+RES_SZ+16)

%define BAR_H     24        ; tool bar
%define FIELD_H   34        ; input row below the tool bar
%define TOP       (BAR_H+FIELD_H)
%define PAD       14        ; text margin
%define INDENT    18        ; translation below the head word
%define FX        (PAD+70)  ; input field
%define FIELD_W   290       ; 30 characters + cursor in Bison 14 (9 px)
%define FONT_ID   0x1200    ; URW Sans (tool bar)
%define BISON_ID  0x0A00    ; Bison, system font (input row, results, hints)
%define ST_BISON  0x80      ; style flag in V_STYLE: Bison instead of URW Sans

; info dialog (built like the BeispielApp 2.4): must match tools/postbuild.pl
%define UI_RES    3         ; interface block
%define D_DLG     0x6e      ; GenSummons "Info ueber Translator"
%define INFO_W    260       ; drawing area in the dialog
%define INFO_H    258
%define BERK_ID   0x0202    ; Berkeley

; colours (true colour with 64K drivers, rounded with 16 colours)
%define C_BG      10,42,92
%define C_HEAD    133,183,235
%define C_NOTE    181,212,244
%define C_TEXT    255,255,255
%define C_PANEL   24,64,124

%macro AREA_RGB 3
 mov al,%1
 mov bl,%2
 mov bh,%3
 call area_rgb
%endmacro
%macro TEXT_RGB 3
 mov al,%1
 mov bl,%2
 mov bh,%3
 call text_rgb
%endmacro

G1_METHOD 0x0a01, app_open
G1_METHOD 0x0a03, app_close
G1_METHOD 0x0004, meta_attach
G1_METHOD 0x0057, view_closed
G1_METHOD 0x0049, view_exposed
G1_METHOD 0x007b, kbd_char
G1_METHOD 0x00c3, mouse_select
G1_METHOD 0x0c00, menu_de_en
G1_METHOD 0x0c01, menu_en_de
G1_METHOD 0x0c03, menu_info
G1_METHOD 0x0c05, menu_copy
G1_METHOD 0x0c04, info_ok

; ======================================================================
; lifecycle
; ======================================================================
app_open:
 push es
 pop ds
 mov di,PROCESS_CLASS
 KCALL 489                        ; ObjCallSuperNoLock
 retf

app_close:
 push es
 pop ds
 call shutdown
 xor cx,cx
 retf

meta_attach:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

view_closed:
 cmp bp,[V_WIN]                   ; BP = the closed window
 jne .other
 mov word [V_WIN],0
.other:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

view_exposed:
 cmp word [V_INFO],0              ; info dialog open and not the main view?
 je .main
 cmp word [V_WIN],0
 je .main
 cmp cx,[V_WIN]
 je .main
 jmp info_exposed
.main:
 mov [V_WIN],cx
 push cx
 cmp word [V_INIT],0
 jne .ready
 call startup
.ready:
 pop di
 KCALL 211                        ; GrCreateState
 KCALL 446                        ; GrBeginUpdate
 call get_bounds
 call paint
 KCALL 447                        ; GrEndUpdate
 KCALL 212                        ; GrDestroyState
 ; the view scrolled by itself (mouse wheel): paint everything again
 cmp word [V_BSEG],0
 je .r
 mov es,[V_BSEG]
 mov ax,[V_OX]
 cmp ax,[es:K_POX]
 jne .moved
 mov ax,[V_OY]
 cmp ax,[es:K_POY]
 je .r
.moved:
 mov ax,[V_OX]
 mov [es:K_POX],ax
 mov ax,[V_OY]
 mov [es:K_POY],ax
 call repaint
.r:
 retf

; redraw outside an exposed event
repaint:
 mov di,[V_WIN]
 or di,di
 jz .no
 KCALL 211
 call get_bounds
 call paint
 KCALL 212
.no:
 ret

; DI = gstate: window size to V_FW/V_FH, draw relative to the visible corner
get_bounds:
 push di
 KCALL 440                        ; GrGetWinBounds -> AX,BX,CX,DX
 pop di
 mov [V_OX],ax
 mov [V_OY],bx
 push ax
 push bx
 push cx
 push dx
 mov si,ax
 or si,bx
 jz .not
 mov dx,ax
 xor cx,cx
 xor ax,ax
 push di
 KCALL 310                        ; GrApplyTranslation (left, top)
 pop di
.not:
 pop dx
 pop cx
 pop bx
 pop ax
 sub cx,ax
 sub dx,bx
 inc cx
 inc dx
 mov [V_FW],cx
 mov [V_FH],dx
 ret

startup:
 mov word [V_INIT],1
 mov word [V_INFO],0
 mov word [V_MODE],0
%ifdef ENGLISH
 mov word [V_DIR],1                ; English > German first
 mov word [V_FILE],0
%else
 mov word [V_DIR],0
 mov word [V_FILE],0
%endif
 mov word [V_ELEN],0
 mov word [V_NRES],0
 mov word [V_MORE],0
 mov word [V_SCR],0
 mov ax,K_SIZE
 mov cx,0xc000                    ; zeroed and locked
 KCALL 0                          ; MemAlloc -> BX handle, AX segment
 jc .nomem
 mov [V_BHAN],bx
 mov [V_BSEG],ax
 mov word [V_RESEND],K_RES
 call open_dict
 ret
.nomem:
 mov word [V_BSEG],0
 ret

shutdown:
 call close_file
 mov bx,[V_BHAN]
 or bx,bx
 jz .nb
 KCALL 2                          ; MemFree
 mov word [V_BHAN],0
 mov word [V_BSEG],0
.nb:
 mov word [V_INIT],0
 ret

; ======================================================================
; data file
; ======================================================================
close_file:
 mov bx,[V_FILE]
 or bx,bx
 jz .r
 mov al,0
 KCALL 54                         ; FileClose
 mov word [V_FILE],0
.r:
 ret

; open TRANSLAT.DAT and read its header; sets V_STATE
open_dict:
 mov word [V_STATE],1
 KCALL 73                         ; FilePushDir
 xor ax,ax                        ; SP_TOP: the GEOWORKS directory
 KCALL 76                         ; FileSetStandardPath
 jc .fail
 xor bx,bx
.try:
 cmp bx,6
 jae .fail
 push bx
 mov si,[cs:prefix_tab+bx]
 mov es,[V_BSEG]
 mov di,K_PATH
 call copy_cs
 mov si,s_datname
 call copy_cs
 mov byte [es:di],0
 push ds
 mov ds,[V_BSEG]
 mov dx,K_PATH
 mov al,0x40                      ; FILE_DENY_NONE | FILE_ACCESS_R
 KCALL 52                         ; FileOpen
 pop ds
 pop bx
 jnc .ok
 add bx,2
 jmp .try
.ok:
 mov [V_FILE],ax
 KCALL 74                         ; FilePopDir
 ; header
 xor cx,cx
 xor dx,dx
 mov di,K_HDR
 mov ax,128
 call read_at
 cmp ax,128
 jne .bad
 mov es,[V_BSEG]
 mov si,s_magic
 xor bx,bx
.m:
 mov al,[cs:si+bx]
 cmp al,[es:K_HDR+bx]
 jne .bad
 inc bx
 cmp bx,8
 jb .m
 cmp word [es:K_HDR+8],1          ; format version
 jne .bad
 cmp word [es:K_HDR+10],PAGE
 jne .bad
 mov word [V_STATE],0
 ret
.bad:
 call close_file
 mov word [V_STATE],2
 ret
.fail:
 KCALL 74
 ret
prefix_tab: dw s_p0, s_p1, s_p2
s_p0: db 'DOCUMENT\TRANSLAT\',0
s_p1: db 'DOCUMENT\',0
s_p2: db 0
s_datname: db 'TRANSLAT.DAT',0
s_magic: db 'GEOTRANS'

; read AX bytes at file offset CX:DX (high:low) to the work block at DI.
; -> AX = bytes read (0 on error)
read_at:
 push ax
 push di
 mov bx,[V_FILE]
 mov al,0
 KCALL 60                         ; FilePos CX:DX from the start
 pop dx
 pop cx
 push cx
 mov bx,[V_FILE]
 push ds
 mov ds,[V_BSEG]
 mov al,0
 KCALL 58                         ; FileRead CX bytes to DS:DX
 pop ds
 pop ax
 jnc .r                           ; all read
 cmp cx,ax                        ; short read: CX = bytes read
 ja .zero
 mov ax,cx
 ret
.zero:
 xor ax,ax
.r:
 ret

; ======================================================================
; search
; ======================================================================
; K_ENT (V_ELEN characters) -> K_Q folded, V_QLEN
fold_query:
 mov es,[V_BSEG]
 xor si,si                        ; source index
 xor di,di                        ; query length
.ch:
 cmp si,[V_ELEN]
 jae .end
 mov bl,[es:K_ENT+si]
 inc si
 xor bh,bh
 mov al,[cs:fold1+bx]
 call .put
 mov al,[cs:fold2+bx]
 call .put
 jmp .ch
.put:
 or al,al
 jz .pr
 cmp al,' '
 jne .add
 or di,di                         ; no leading or double spaces
 jz .pr
 cmp byte [es:K_Q+di-1],' '
 je .pr
.add:
 cmp di,QMAX
 jae .pr
 mov [es:K_Q+di],al
 inc di
.pr:
 ret
.end:
 or di,di                         ; no trailing space
 jz .z
 cmp byte [es:K_Q+di-1],' '
 jne .z
 dec di
 jmp .end
.z:
 mov byte [es:K_Q+di],0
 mov [V_QLEN],di
 ret

; ES:SI key, CX length against K_Q.
; -> AL = 0 query is the start of the key, 1 key below, 2 key above
cmp_key:
 xor bx,bx
.l:
 mov al,[es:K_Q+bx]
 or al,al
 jz .match
 cmp bx,cx
 jae .below
 cmp [es:si+bx],al
 jb .below
 ja .above
 inc bx
 jmp .l
.match:
 xor al,al
 ret
.below:
 mov al,1
 ret
.above:
 mov al,2
 ret

; the search for the typed text: results to K_RES, V_NRES, V_MORE
do_search:
 mov word [V_NRES],0
 mov word [V_MORE],0
 mov word [V_RESEND],K_RES
 mov word [V_SCR],0
 cmp word [V_BSEG],0
 jne .blk
 ret
.blk:
 mov es,[V_BSEG]
 mov byte [es:K_COPIED],0
 call fold_query
 cmp word [V_STATE],0
 jne .r0
 cmp word [V_QLEN],0
 jne .go
.r0:
 ret
.go:
 ; the direction's part of the header: pages, index, first page
 mov es,[V_BSEG]
 mov bx,[V_DIR]
 mov ax,14
 mul bx
 add ax,K_HDR+16
 mov [V_TMP],ax                   ; offset of the direction's header part
 mov bx,ax
 mov ax,[es:bx]
 mov [V_NP],ax
 or ax,ax
 jz .r0
 ; binary search: first page whose first key is not below the query
 mov word [V_LO],0
 mov [V_HI],ax
.bs:
 mov ax,[V_LO]
 cmp ax,[V_HI]
 jae .bsdone
 add ax,[V_HI]
 rcr ax,1
 push ax                          ; mid
 mov cx,32
 mul cx                           ; DX:AX = mid * 32
 mov es,[V_BSEG]
 mov bx,[V_TMP]
 add ax,[es:bx+2]
 adc dx,[es:bx+4]
 mov cx,dx
 mov dx,ax
 mov ax,32
 mov di,K_IBUF
 call read_at
 pop dx                           ; mid
 cmp ax,32
 jne .r0
 mov es,[V_BSEG]
 mov si,K_IBUF
 xor cx,cx                        ; key length: up to the NUL
.kl:
 cmp cx,31
 jae .kd
 mov bx,cx
 cmp byte [es:si+bx],0
 je .kd
 inc cx
 jmp .kl
.kd:
 push dx
 call cmp_key
 pop dx
 cmp al,1
 jne .notbelow
 inc dx
 mov [V_LO],dx
 jmp .bs
.notbelow:
 mov [V_HI],dx
 jmp .bs
.bsdone:
 mov ax,[V_LO]
 or ax,ax
 jz .p0
 dec ax
.p0:
 mov [V_P],ax
 ; scan the pages
.page:
 mov ax,[V_P]
 cmp ax,[V_NP]
 jae .done
 mov cx,PAGE
 mul cx                           ; DX:AX = page * 4096
 mov es,[V_BSEG]
 mov bx,[V_TMP]
 add ax,[es:bx+6]
 adc dx,[es:bx+8]
 mov cx,dx
 mov dx,ax
 mov ax,PAGE
 mov di,K_PAGE
 call read_at
 cmp ax,PAGE
 jne .done
 mov word [V_POS],0
.rec:
 mov es,[V_BSEG]
 mov bx,[V_POS]
 cmp bx,PAGE-6
 ja .nextpage
 mov cl,[es:K_PAGE+bx]
 xor ch,ch
 jcxz .nextpage
 cmp cx,31
 ja .nextpage                     ; damaged page
 lea si,[bx+K_PAGE+1]
 mov ax,bx
 add ax,cx
 add ax,5
 mov [V_POS],ax                   ; next record
 call cmp_key
 cmp al,1
 je .rec                          ; key below the query: go on
 cmp al,2
 je .done                         ; key above: no more results
 ; SI+CX = text offset of the record
 add si,cx
 mov ax,[es:si]
 mov dx,[es:si+2]
 call add_result
 cmp word [V_MORE],0
 jne .done
 jmp .rec
.nextpage:
 inc word [V_P]
 jmp .page
.done:
 ret

; DX:AX = text offset: add the text to the results (once)
add_result:
 mov es,[V_BSEG]
 ; already there?
 mov cx,[V_NRES]
 mov di,K_OFFS
.dup:
 jcxz .new
 cmp [es:di],ax
 jne .nx
 cmp [es:di+2],dx
 je .r
.nx:
 add di,4
 dec cx
 jmp .dup
.new:
 cmp word [V_NRES],MAXRES
 jb .room
 mov word [V_MORE],1
.r:
 ret
.room:
 mov [es:di],ax                   ; (stays valid only if it is added)
 mov [es:di+2],dx
 mov cx,dx
 mov dx,ax
 mov ax,TXT_SZ-1
 mov di,K_TXT
 call read_at
 mov es,[V_BSEG]
 mov bx,ax
 mov byte [es:K_TXT+bx],0
 ; length up to the NUL, position of the TAB
 xor bx,bx
 mov word [V_TMP2],0xffff
.len:
 mov al,[es:K_TXT+bx]
 or al,al
 jz .lend
 cmp al,9
 jne .nt
 cmp word [V_TMP2],0xffff
 jne .nt
 mov [V_TMP2],bx
.nt:
 inc bx
 jmp .len
.lend:
 or bx,bx
 jz .r
 mov [V_RLEN],bx
 ; room in the result buffer?
 mov ax,[V_RESEND]
 add ax,bx
 inc ax
 cmp ax,K_RES+RES_SZ
 jbe .fits
 mov word [V_MORE],1
 ret
.fits:
 mov di,[V_RESEND]
 cmp word [V_TMP2],0xffff
 je .asis
 cmp word [V_DIR],0
 je .asis
 ; English > German: the English part first
 mov si,[V_TMP2]
 inc si
.e1:
 cmp si,[V_RLEN]
 jae .e2
 mov al,[es:K_TXT+si]
 mov [es:di],al
 inc si
 inc di
 jmp .e1
.e2:
 mov byte [es:di],9
 inc di
 xor si,si
.e3:
 cmp si,[V_TMP2]
 jae .term
 mov al,[es:K_TXT+si]
 mov [es:di],al
 inc si
 inc di
 jmp .e3
.asis:
 xor si,si
.a1:
 cmp si,[V_RLEN]
 jae .term
 mov al,[es:K_TXT+si]
 mov [es:di],al
 inc si
 inc di
 jmp .a1
.term:
 mov byte [es:di],0
 inc di
 mov [V_RESEND],di
 inc word [V_NRES]
 ret

; ======================================================================
; drawing helpers (DI = gstate)
; ======================================================================
area_rgb:                         ; AL,BL,BH = red, green, blue
 push di
 mov ah,0x80
 KCALL 355                        ; GrSetAreaColor
 pop di
 ret
text_rgb:
 push di
 mov ah,0x80
 KCALL 359                        ; GrSetTextColor
 pop di
 ret
set_area:                         ; AL = palette index
 push di
 xor ah,ah
 KCALL 355
 pop di
 ret
set_tcol:
 push di
 xor ah,ah
 KCALL 359
 pop di
 ret
fill:                             ; AX,BX,CX,DX = left,top,right,bottom
 push di
 KCALL 336                        ; GrFillRect
 pop di
 ret
; AX = size, BL = style bits (0x20 bold, ST_BISON = Bison instead of URW Sans;
; Bison has bitmaps in 9, 12 and 14 point only)
set_font:
 push di
 push bx
 mov [V_SIZE],ax
 mov [V_STYLE],bl
 mov dx,ax
 mov cx,FONT_ID
 test bl,ST_BISON
 jz .f
 mov cx,BISON_ID
.f:
 xor ah,ah
 KCALL 366                        ; GrSetFont
 pop bx
 pop di
 push di
 mov al,bl
 and al,0x7f
 mov ah,0xff
 KCALL 362                        ; GrSetTextStyle
 pop di
 ret
; DS:SI NUL terminated at AX,BX
text_ds:
 push di
 push si
 xor cx,cx
 KCALL 330                        ; GrDrawText
 pop si
 pop di
 ret
; work block K_MSG at AX,BX
text_msg:
 push ds
 mov ds,[V_BSEG]
 mov si,K_MSG
 call text_ds
 pop ds
 ret

; line height for V_SIZE -> AX
line_h:
 mov ax,[V_SIZE]
 mov bx,ax
 shr bx,1
 shr bx,1
 add ax,bx
 add ax,2
 ret

; ES:SI text, CX length: word wrapped between V_XL and V_XR from V_CY on
; (V_ALIGN 1 = right aligned). V_CY moves below the text.
draw_wrapped:
 mov [V_TEND],si
 add [V_TEND],cx
 mov ax,[V_XR]
 sub ax,[V_XL]
 cmp ax,40
 jge .w
 mov ax,40
.w:
 mov cx,960                       ; small reserve
 mul cx
 mov [V_LIML],ax
 mov [V_LIMH],dx
.line:
 cmp si,[V_TEND]
 jae .done
 cmp byte [es:si],' '
 jne .ls
 inc si
 jmp .line
.ls:
 mov word [V_ACCL],0
 mov word [V_ACCH],0
 mov word [V_LSP],0
 mov bx,si
.scan:
 cmp bx,[V_TEND]
 jae .end
 mov al,[es:bx]
 cmp al,' '
 jne .ns
 mov [V_LSP],bx
.ns:
 call char_units
 add [V_ACCL],ax
 adc [V_ACCH],dx
 mov ax,[V_ACCH]
 cmp ax,[V_LIMH]
 jb .fits
 ja .over
 mov ax,[V_ACCL]
 cmp ax,[V_LIML]
 jbe .fits
.over:
 mov cx,[V_LSP]
 cmp cx,si
 ja .atsp
 cmp bx,si
 jne .atbx
 inc bx
.atbx:
 mov cx,bx
 mov dx,bx
 jmp .emit
.atsp:
 mov dx,cx
 inc dx
 jmp .emit
.fits:
 inc bx
 jmp .scan
.end:
 mov cx,[V_TEND]
 mov dx,cx
.emit:
 push dx
 sub cx,si
 call emit_line
 call line_h
 add [V_CY],ax
 pop si
 jmp .line
.done:
 ret

; AL = character -> DX:AX = width * size (units of 1/1000 point)
char_units:
 push bx
 xor ah,ah
 test byte [V_STYLE],ST_BISON
 jz .urw
 ; Bison: pixel widths of the bitmap size * 1000
 sub al,0x20
 jb .zero
 mov bx,ax
 add bx,bisw9
 cmp word [V_SIZE],12
 jb .bw
 add bx,bisw12-bisw9
 cmp word [V_SIZE],14
 jb .bw
 add bx,bisw14-bisw12
.bw:
 mov al,[cs:bx]
 xor ah,ah
 mov bx,1000
 mul bx
 pop bx
 ret
.zero:
 xor ax,ax
 xor dx,dx
 pop bx
 ret
.urw:
 mov bx,ax
 shl bx,1
 test byte [V_STYLE],0x20
 jz .reg
 mov ax,[cs:wtab+bx]
 jmp .mul
.reg:
 mov ax,[cs:wtab_r+bx]
.mul:
 mul word [V_SIZE]
 pop bx
 ret

; ES:SI, CX characters at V_CY (left or right aligned)
emit_line:
 push si
 push cx
 mov ax,[V_XL]
 cmp word [V_ALIGN],0
 je .pos
 ; width of the line in points
 push si
 push cx
 xor bx,bx
 mov [V_ACCL],bx
 mov [V_ACCH],bx
.wl:
 jcxz .wd
 mov al,[es:si]
 push cx
 call char_units
 pop cx
 add [V_ACCL],ax
 adc [V_ACCH],dx
 inc si
 dec cx
 jmp .wl
.wd:
 mov ax,[V_ACCL]
 mov dx,[V_ACCH]
 mov cx,1000
 div cx
 pop cx
 pop si
 mov bx,ax
 mov ax,[V_XR]
 sub ax,bx
.pos:
 mov bx,[V_CY]
 cmp bx,TOP-40                    ; far above the visible text: skip
 jl .skip
 cmp bx,[V_FH]
 jg .skip
 pop cx
 pop si
 push si
 push cx
 push es
 push ds
 push es
 pop ds
 push di
 KCALL 330                        ; GrDrawText DS:SI, CX characters
 pop di
 pop ds
 pop es
.skip:
 pop cx
 pop si
 ret

; CS:SI NUL terminated: draw wrapped
draw_cs:
 push cs
 pop es
 xor cx,cx
 push si
.l:
 cmp byte [cs:si],0
 je .e
 inc si
 inc cx
 jmp .l
.e:
 pop si
 jmp draw_wrapped

; K_MSG: draw wrapped
draw_msg:
 mov es,[V_BSEG]
 mov si,K_MSG
 xor cx,cx
.l:
 cmp byte [es:si],0
 je .e
 inc si
 inc cx
 jmp .l
.e:
 mov si,K_MSG
 jmp draw_wrapped

; AX = size: light blue / white / pale blue, regular weight
head_font:
 push ax
 TEXT_RGB C_HEAD
 pop ax
 jmp plain_font
white_font:
 push ax
 TEXT_RGB C_TEXT
 pop ax
 jmp plain_font
note_font:
 push ax
 TEXT_RGB C_NOTE
 pop ax
plain_font:                       ; Bison in 9, 12 or 14 point
 mov bl,ST_BISON
 jmp set_font

; ======================================================================
; paint
; ======================================================================
paint:
 cmp word [V_BSEG],0
 je .bar
 AREA_RGB C_BG
 xor ax,ax
 mov bx,TOP
 mov cx,[V_FW]
 mov dx,[V_FH]
 call fill
 mov word [V_XL],PAD
 mov ax,[V_FW]
 sub ax,PAD
 mov [V_XR],ax
 mov word [V_ALIGN],0
 mov ax,TOP+10
 sub ax,[V_SCR]
 mov [V_CY],ax
 call paint_results
 mov ax,[V_CY]
 add ax,[V_SCR]
 sub ax,TOP
 mov [V_CONTH],ax
 call field_row
.bar:
 call tool_bar
 ret

; the results (or a hint)
paint_results:
 cmp word [V_STATE],0
 je .file
 mov ax,14
 call head_font
 mov si,s_nofile0
 cmp word [V_STATE],1
 je .nf
 mov si,s_badfile0
.nf:
 call draw_cs
 add word [V_CY],8
 mov ax,12
 call white_font
 mov si,s_nofile1
 call draw_cs
 add word [V_CY],6
 mov si,s_nofile2
 call draw_cs
 ret
.file:
 cmp word [V_QLEN],0
 jne .query
 ; nothing typed yet: how it works
 mov ax,14
 call head_font
 mov si,s_intro0
 call draw_cs
 add word [V_CY],8
 mov ax,12
 call white_font
 mov si,s_intro1
 call draw_cs
 add word [V_CY],6
 mov si,s_intro2
 call draw_cs
 add word [V_CY],6
 mov si,s_intro3
 call draw_cs
 ret
.query:
 cmp word [V_NRES],0
 jne .list
 mov ax,14
 call head_font
 mov si,s_none
 call draw_cs
 add word [V_CY],6
 mov ax,12
 call white_font
 mov si,s_none2
 call draw_cs
 ret
.list:
 mov es,[V_BSEG]
 mov si,K_RES
 xor bx,bx                        ; result number
.res:
 cmp bx,[V_NRES]
 jae .end
 push bx
 shl bx,1
 mov ax,[V_CY]
 mov [es:K_RY+bx],ax
 ; head word up to the TAB (BX: DI is the gstate!)
 mov bx,si
 xor cx,cx
.hl:
 mov al,[es:bx]
 or al,al
 jz .hd
 cmp al,9
 je .hd
 inc bx
 inc cx
 jmp .hl
.hd:
 push bx                          ; at the TAB (or NUL)
 push si
 push cx
 mov ax,12
 call head_font
 pop cx
 pop si
 mov es,[V_BSEG]
 mov word [V_XL],PAD
 call draw_wrapped
 pop si
 mov es,[V_BSEG]
 cmp byte [es:si],0
 je .rend
 inc si                           ; translation up to the NUL
 mov bx,si
 xor cx,cx
.tl:
 cmp byte [es:bx],0
 je .td
 inc bx
 inc cx
 jmp .tl
.td:
 push bx
 push si
 push cx
 mov ax,12
 call white_font
 pop cx
 pop si
 mov es,[V_BSEG]
 mov word [V_XL],PAD+INDENT
 call draw_wrapped
 pop si
.rend:
 mov es,[V_BSEG]
 inc si                           ; behind the NUL
 mov word [V_XL],PAD
 add word [V_CY],7
 pop bx
 inc bx
 jmp .res
.end:
 shl bx,1
 mov ax,[V_CY]
 mov [es:K_RY+bx],ax
 cmp word [V_MORE],0
 je .r
 mov ax,12
 call note_font
 mov si,s_more
 call draw_cs
.r:
 ret

%ifdef ENGLISH
s_nofile0: db 'The dictionary is missing',0
s_badfile0: db 'TRANSLAT.DAT is not a Translator file',0
s_nofile1: db 'Translator needs the file TRANSLAT.DAT. Please copy it to the folder DOCUMENT\TRANSLAT in the GeoWorks directory (or to DOCUMENT) and start Translator again.',0
s_nofile2: db 'The file is made on the PC with the converter from the free Ding dictionary (de-en.txt, TU Chemnitz).',0
s_intro0: db 'Welcome to Translator',0
s_intro1: db 'Just type a word ',0xd0,' the results appear at once. German umlauts may be typed or left out: hauser also finds H',0x8a,'user.',0
s_intro2: db 'Tab or the button at the top left switches between English ',0xc8,' German and German ',0xc8,' English. Esc clears the entry.',0
s_intro3: db 'A click on a result looks its translation up in the other direction.',0
s_none: db 'No results',0
s_none2: db 'No entry begins with this word. Maybe the other direction is meant (Tab)?',0
s_more: db 'There are more results. A longer word narrows them down.',0
%else
s_nofile0: db 'Das W',0x9a,'rterbuch fehlt',0
s_badfile0: db 'TRANSLAT.DAT ist keine Translator-Datei',0
s_nofile1: db 'Translator braucht die Datei TRANSLAT.DAT. Bitte in den Ordner DOCUMENT\TRANSLAT im GeoWorks-Verzeichnis kopieren (oder nach DOCUMENT) und Translator neu starten.',0
s_nofile2: db 'Die Datei entsteht auf dem PC mit dem Umwandler aus dem freien W',0x9a,'rterbuch Ding (de-en.txt, TU Chemnitz).',0
s_intro0: db 'Willkommen bei Translator',0
s_intro1: db 'Einfach ein Wort eintippen ',0xd0,' die Treffer erscheinen sofort. Umlaute kann man eingeben oder weglassen: hauser findet auch H',0x8a,'user.',0
s_intro2: db 'Tab oder der Knopf links oben wechselt zwischen Deutsch ',0xc8,' Englisch und Englisch ',0xc8,' Deutsch. Esc l',0x9a,'scht die Eingabe.',0
s_intro3: db 'Ein Klick auf einen Treffer schl',0x8a,'gt seine ',0x86,'bersetzung in der anderen Richtung nach.',0
s_none: db 'Keine Treffer',0
s_none2: db 'Kein Eintrag beginnt mit diesem Suchwort. Vielleicht ist die andere Richtung gemeint (Tab)?',0
s_more: db 'Es gibt weitere Treffer. Ein l',0x8a,'ngeres Suchwort grenzt sie ein.',0
%endif

; the input row: direction, input field, number of results
field_row:
 AREA_RGB C_PANEL
 xor ax,ax
 mov bx,BAR_H
 mov cx,[V_FW]
 mov dx,TOP
 call fill
 mov ax,12
 call head_font
 mov si,s_de
 cmp word [V_DIR],0
 je .lab
 mov si,s_en
.lab:
 mov ax,PAD
 mov bx,BAR_H+10
 push ds
 push cs
 pop ds
 call text_ds
 pop ds
 ; sunken white field
 mov word [B_L],FX
 mov word [B_T],BAR_H+5
 mov word [B_R],FX+FIELD_W
 mov word [B_B],TOP-5
 mov byte [B_SUNK],1
 call bevel
 mov al,15
 call set_area
 mov ax,FX+2
 mov bx,BAR_H+7
 mov cx,FX+FIELD_W-2
 mov dx,TOP-7
 call fill
 ; typed text and the cursor
 xor ax,ax
 call set_tcol
 mov ax,14
 mov bl,ST_BISON
 call set_font
 push di
 mov es,[V_BSEG]
 mov di,K_MSG
 mov cx,[V_ELEN]
 push ds
 mov ds,[V_BSEG]
 mov si,K_ENT
 rep movsb
 pop ds
 mov al,'_'
 stosb
 mov byte [es:di],0
 pop di
 mov ax,FX+5
 mov bx,BAR_H+8
 call text_msg
 ; number of results
 cmp word [V_STATE],0
 jne .r
 cmp word [V_QLEN],0
 je .r
 mov ax,12
 call note_font
 push di
 mov es,[V_BSEG]
 mov di,K_MSG
 mov ax,[V_NRES]
 call put_num
 cmp word [V_MORE],0
 je .nm
 mov byte [es:di],'+'
 inc di
.nm:
 mov si,s_hits
 call copy_cs
 mov byte [es:di],0
 pop di
 mov ax,FX+FIELD_W+12
 mov bx,BAR_H+11
 call text_msg
.r:
 ret
%ifdef ENGLISH
s_de: db 'German:',0
s_en: db 'English:',0
s_hits: db ' found',0
%else
s_de: db 'Deutsch:',0
s_en: db 'Englisch:',0
s_hits: db ' Treffer',0
%endif

; ======================================================================
; tool bar with own buttons
; ======================================================================
NBTN equ 6
btn_x:   dw 6, 132, 198, 252, 314, 384
btn_w:   dw 122, 62, 50, 58, 66, 40
btn_lbl: dw s_b0, s_b1, s_b2, s_b3, s_b4, s_b5
%ifdef ENGLISH
s_b0:  db 'German ',0xc8,' English',0
s_b0e: db 'English ',0xc8,' German',0
s_b1:  db 'Clear',0
s_b2:  db 'Up',0
s_b3:  db 'Down',0
s_b4:  db 'Copy',0
s_b5:  db 'Info',0
s_copied: db 'copied',0
%else
s_b0:  db 'Deutsch ',0xc8,' Englisch',0
s_b0e: db 'Englisch ',0xc8,' Deutsch',0
s_b1:  db 'L',0x9a,'schen',0
s_b2:  db 'Hoch',0
s_b3:  db 'Runter',0
s_b4:  db 'Kopieren',0
s_b5:  db 'Info',0
s_copied: db 'kopiert',0
%endif

; label of button SI -> CS:SI
btn_label:
 mov bx,si
 shl bx,1
 mov si,[cs:btn_lbl+bx]
 or bx,bx
 jnz .r
 cmp word [V_DIR],0
 je .r
 mov si,s_b0e
.r:
 ret

tool_bar:
 mov al,7
 call set_area
 xor ax,ax
 xor bx,bx
 mov cx,[V_FW]
 mov dx,BAR_H
 call fill
 mov ax,10
 mov bl,0
 call set_font
 xor si,si
.b:
 cmp si,NBTN
 jae .d
 mov bx,si
 shl bx,1
 mov ax,[cs:btn_x+bx]
 mov [B_L],ax
 add ax,[cs:btn_w+bx]
 mov [B_R],ax
 mov word [B_T],3
 mov word [B_B],BAR_H-3
 mov byte [B_SUNK],0
 push si
 call bevel
 pop si
 xor ax,ax
 call set_tcol
 ; centre the label: (button width - text width) / 2
 push si
 call btn_label
 push si
 xor cx,cx
 mov [V_ACCL],cx
 mov [V_ACCH],cx
.len:
 mov al,[cs:si]
 or al,al
 jz .lend
 call char_units
 add [V_ACCL],ax
 adc [V_ACCH],dx
 inc si
 jmp .len
.lend:
 pop si                           ; label
 pop bx                           ; button number
 push bx
 shl bx,1
 mov ax,[V_ACCL]
 mov dx,[V_ACCH]
 mov cx,1000
 div cx
 mov dx,[cs:btn_w+bx]
 sub dx,ax
 sar dx,1
 jns .pos
 xor dx,dx
.pos:
 mov ax,[cs:btn_x+bx]
 add ax,dx
 push ds
 push cs
 pop ds
 mov bx,6
 call text_ds
 pop ds
 pop si
 inc si
 jmp .b
.d:
 cmp word [V_BSEG],0
 je .r
 mov es,[V_BSEG]
 cmp byte [es:K_COPIED],0
 je .r
 xor ax,ax
 call set_tcol
 mov ax,432
 mov bx,6
 push ds
 push cs
 pop ds
 mov si,s_copied
 call text_ds
 pop ds
.r:
 ret

; Motif style 3D box [B_L],[B_T],[B_R],[B_B] (right/bottom exclusive)
bevel:
 mov al,7
 call set_area
 mov ax,[B_L]
 mov bx,[B_T]
 mov cx,[B_R]
 mov dx,[B_B]
 call fill
 mov al,15
 cmp byte [B_SUNK],0
 je .l1
 mov al,8
.l1:
 call set_area
 mov ax,[B_L]
 mov bx,[B_T]
 mov cx,[B_R]
 mov dx,bx
 inc dx
 call fill
 mov ax,[B_L]
 mov bx,[B_T]
 mov cx,ax
 inc cx
 mov dx,[B_B]
 call fill
 mov al,8
 cmp byte [B_SUNK],0
 je .l2
 mov al,15
.l2:
 call set_area
 mov ax,[B_L]
 inc ax
 mov dx,[B_B]
 mov bx,dx
 dec bx
 mov cx,[B_R]
 call fill
 mov cx,[B_R]
 mov ax,cx
 dec ax
 mov bx,[B_T]
 inc bx
 mov dx,[B_B]
 call fill
 ret

; ======================================================================
; input
; ======================================================================
kbd_char:
 test dl,0x81                     ; key release / state key
 jz .press
 jmp .pass
.press:
 cmp word [V_INIT],0
 jne .i1
 jmp .pass
.i1:
 cmp word [V_BSEG],0
 jne .i2
 jmp .pass
.i2:
 cmp word [V_INFO],0              ; ESC closes an open info dialog
 je .search
 cmp cl,0x1b
 jne .search
 call close_info
 jmp .done
.search:
 cmp ch,0xff
 je .ctrl
 or ch,ch                         ; ordinary characters only
 jnz .pass
 cmp cl,0x20
 jae .type
 jmp .pass
.ctrl:
 cmp cl,0x90
 je .up
 cmp cl,0x91
 je .down
 cmp cl,0x96
 je .pgup
 cmp cl,0x97
 je .pgdn
 cmp cl,0x08                      ; Backspace
 je .back
 cmp cl,0x1b                      ; Esc
 je .clear
 cmp cl,0x09                      ; Tab
 je .toggle
 cmp cl,0x0d                      ; Enter: search again
 je .again
 cmp cl,'0'                       ; numeric keypad digits
 jb .pass
 cmp cl,'9'
 ja .pass
.type:
 cmp word [V_ELEN],ENT_MAX
 jae .done
 mov es,[V_BSEG]
 mov bx,[V_ELEN]
 mov [es:K_ENT+bx],cl
 inc word [V_ELEN]
 jmp .again
.back:
 cmp word [V_ELEN],0
 je .done
 dec word [V_ELEN]
 jmp .again
.clear:
 mov word [V_ELEN],0
 jmp .again
.toggle:
 xor word [V_DIR],1
.again:
 call do_search
 jmp .redraw
.up:
 mov ax,-30
 jmp .scroll
.down:
 mov ax,30
 jmp .scroll
.pgup:
 mov ax,[V_FH]
 sub ax,TOP+30
 neg ax
 jmp .scroll
.pgdn:
 mov ax,[V_FH]
 sub ax,TOP+30
.scroll:
 add ax,[V_SCR]
 call clamp_scr
 cmp ax,[V_SCR]
 je .done
 mov [V_SCR],ax
.redraw:
 call repaint
.done:
 retf
.pass:
 mov di,PROCESS_CLASS
 KCALL 489
 retf

; AX = wanted scroll -> AX clamped to 0 .. text height - visible height
clamp_scr:
 mov bx,[V_CONTH]
 add bx,PAD
 mov cx,[V_FH]
 sub cx,TOP
 sub bx,cx
 jg .m
 xor bx,bx
.m:
 cmp ax,bx
 jle .l
 mov ax,bx
.l:
 or ax,ax
 jge .r
 xor ax,ax
.r:
 ret

; scroll by a page: AX = +1 down, -1 up
page_scroll:
 mov bx,[V_FH]
 sub bx,TOP+30
 cmp ax,0
 jge .d
 neg bx
.d:
 mov ax,bx
 add ax,[V_SCR]
 call clamp_scr
 mov [V_SCR],ax
 ret

mouse_select:
 cmp word [V_INIT],0
 jne .m1
 jmp .done
.m1:
 cmp word [V_BSEG],0
 jne .m2
 jmp .done
.m2:
 sub cx,[V_OX]                    ; document -> window coordinates
 sub dx,[V_OY]
 cmp dx,BAR_H
 jge .below
 xor si,si
.btn:
 cmp si,NBTN
 jae .done
 mov bx,si
 shl bx,1
 mov ax,[cs:btn_x+bx]
 cmp cx,ax
 jl .nb
 add ax,[cs:btn_w+bx]
 cmp cx,ax
 jl .hit
.nb:
 inc si
 jmp .btn
.hit:
 cmp si,0
 je .toggle
 cmp si,1
 je .clear
 cmp si,2
 je .up
 cmp si,3
 je .down
 cmp si,4
 je .copy
 call open_info                   ; Info
 jmp .done
.toggle:
 xor word [V_DIR],1
 call do_search
 jmp .redraw
.clear:
 mov word [V_ELEN],0
 call do_search
 jmp .redraw
.up:
 mov ax,-1
 call page_scroll
 jmp .redraw
.down:
 mov ax,1
 call page_scroll
 jmp .redraw
.copy:
 call copy_results
 jmp .redraw
.below:
 cmp dx,TOP
 jl .done
 call click_result
 jc .done
.redraw:
 call repaint
.done:
 mov ax,0x8000                    ; MRF_PROCESSED
 retf

; click at window y DX in the results: look its translation up in the
; other direction. CF = nothing done
click_result:
 cmp word [V_STATE],0
 jne .no
 mov cx,[V_NRES]
 jcxz .no
 mov es,[V_BSEG]
 xor bx,bx
.f:
 cmp bx,cx
 jae .no
 push bx
 shl bx,1
 cmp dx,[es:K_RY+bx]
 jl .nf
 cmp dx,[es:K_RY+bx+2]
 jl .hit
.nf:
 pop bx
 inc bx
 jmp .f
.no:
 stc
 ret
.hit:
 pop bx
 ; skip BX results
 mov si,K_RES
.sk:
 or bx,bx
 jz .at
.s1:
 cmp byte [es:si],0
 je .s2
 inc si
 jmp .s1
.s2:
 inc si
 dec bx
 jmp .sk
.at:
 ; the translation starts behind the TAB
.t:
 mov al,[es:si]
 or al,al
 jz .no
 inc si
 cmp al,9
 jne .t
.sp:
 cmp byte [es:si],' '
 jne .cp
 inc si
 jmp .sp
.cp:
 ; first alternative: up to ; , { [ ( | / or the end
 xor di,di
.c:
 cmp di,ENT_MAX
 jae .cd
 mov al,[es:si]
 or al,al
 jz .cd
 push di
 mov di,stop_chars
.st:
 cmp byte [cs:di],0
 je .ok
 cmp al,[cs:di]
 je .stop
 inc di
 jmp .st
.stop:
 pop di
 jmp .cd
.ok:
 pop di
 mov [es:K_ENT+di],al
 inc si
 inc di
 jmp .c
.cd:
 ; no trailing spaces
 or di,di
 jz .no
 cmp byte [es:K_ENT+di-1],' '
 jne .set
 dec di
 jmp .cd
.set:
 mov [V_ELEN],di
 xor word [V_DIR],1
 call do_search
 clc
 ret
stop_chars: db ';,{[(|/',0

; ======================================================================
; menus
; ======================================================================
menu_de_en:
 xor ax,ax
 jmp set_dir
menu_en_de:
 mov ax,1
set_dir:
 cmp word [V_BSEG],0
 je .r
 mov [V_DIR],ax
 mov word [V_MODE],0
 call do_search
 call repaint
.r:
 retf

menu_info:
 call open_info
 retf

; ======================================================================
; info dialog (pattern: BeispielApp 2.4, "Info ueber ..." like FreeGEOS)
; A GenSummons with a small GenView of fixed size; the process draws name,
; version, logo, copyright and the dictionary lines itself, each line
; centred with the Berkeley widths. Closing: OK (state 0x80 closes it,
; message 0x0C04 reports it), Enter, or ESC (OK moniker byte 0xFE).
; ======================================================================
open_info:
 mov word [V_INFO],1
 mov ax,0x4197                    ; MSG_GEN_INTERACTION_INITIATE
 jmp ui_dlg
close_info:
 mov word [V_INFO],0
 mov ax,0x419a                    ; MSG_GEN_INTERACTION_DISMISS
ui_dlg:
 push bx
 push di
 push ax
 mov bx,UI_RES
 KCALL 150                        ; GeodeGetResourceHandle
 pop ax
 mov si,D_DLG
 mov di,0x80c0
 KCALL 169                        ; ObjMessage (call)
 pop di
 pop bx
 ret

; OK in the info dialog (it closes itself)
info_ok:
 mov word [V_INFO],0
 retf

; CX = window of the info view (the main view's sizes stay as they were)
info_exposed:
 push word [V_FW]
 push word [V_FH]
 push word [V_OX]
 push word [V_OY]
 push cx
 mov di,cx
 KCALL 211                        ; GrCreateState
 KCALL 446                        ; GrBeginUpdate
 call get_bounds
 pop cx
 cmp word [V_FW],INFO_W+8
 ja .big
 cmp word [V_FH],INFO_H+8
 ja .big
 call paint_info
 pop word [V_OY]
 pop word [V_OX]
 pop word [V_FH]
 pop word [V_FW]
 jmp .end
.big:                             ; too big: a new main window after all
 add sp,8
 mov [V_WIN],cx
 call paint
.end:
 KCALL 447                        ; GrEndUpdate
 KCALL 212                        ; GrDestroyState
 retf

paint_info:
 mov al,7                         ; dialog grey (Motif)
 call set_area
 xor ax,ax
 xor bx,bx
 mov cx,[V_FW]
 mov dx,[V_FH]
 call fill
 xor ax,ax                        ; black
 call set_tcol
 mov ax,14
 call berk_font
 mov si,s_iname
 mov bx,6
 call center_cs
 mov ax,12
 call berk_font
 mov si,s_iver
 mov bx,28
 call center_cs
 ; logo 72x72 in the middle
 mov ax,[V_FW]
 sub ax,72
 sar ax,1
 mov bx,52
 push di
 push ds
 push cs
 pop ds
 mov si,logo_bmp
 xor dx,dx                        ; no callback
 xor cx,cx
 KCALL 326                        ; GrDrawBitmap
 pop ds
 pop di
 mov si,s_icopy
 mov bx,132
 call center_cs
 mov si,s_iauth
 mov bx,150
 call center_cs
 ; the dictionary
 mov ax,10
 call berk_font
 mov si,s_idesc
 mov bx,180
 call center_cs
 mov si,s_idict
 mov bx,195
 call center_cs
 mov si,s_irich
 mov bx,210
 call center_cs
 mov si,s_igpl
 mov bx,225
 call center_cs
 ; source of the open TRANSLAT.DAT (or: missing)
 mov si,s_inofile
 cmp word [V_STATE],0
 jne .cs
 cmp word [V_BSEG],0
 je .cs
 push di
 mov es,[V_BSEG]
 mov di,K_MSG
 mov si,s_istand
 call copy_cs
 mov si,K_HDR+64
 mov cx,40
.src:
 mov al,[es:si]
 or al,al
 jz .se
 mov [es:di],al
 inc si
 inc di
 loop .src
.se:
 mov byte [es:di],0
 pop di
 mov si,K_MSG
 mov bx,240
 jmp center_es
.cs:
 mov bx,240
 jmp center_cs

; AX = size (9, 10, 12, 14, 18): Berkeley, plain
berk_font:
 push di
 mov bx,bw9
 cmp ax,10
 jb .t
 mov bx,bw10
 cmp ax,12
 jb .t
 mov bx,bw12
 cmp ax,14
 jb .t
 mov bx,bw14
 cmp ax,18
 jb .t
 mov bx,bw18
.t:
 mov [V_WTAB],bx
 mov dx,ax
 mov cx,BERK_ID
 xor ah,ah
 KCALL 366                        ; GrSetFont
 pop di
 push di
 xor al,al
 mov ah,0xff
 KCALL 362                        ; GrSetTextStyle: all styles off
 pop di
 ret

; CS:SI NUL terminated, centred in line BX
center_cs:
 push cs
 pop es
; ES:SI NUL terminated, centred in line BX
center_es:
 push bx
 xor dx,dx                        ; width in pixels
 push si
.w:
 mov al,[es:si]
 or al,al
 jz .e
 inc si
 sub al,0x20
 jb .w
 xor ah,ah
 mov bx,ax
 add bx,[V_WTAB]
 mov al,[cs:bx]
 add dx,ax
 jmp .w
.e:
 pop si
 pop bx
 mov ax,[V_FW]
 sub ax,dx
 sar ax,1
 jns .x
 xor ax,ax
.x:
 push di
 push si
 push ds
 push es
 pop ds
 xor cx,cx
 KCALL 330                        ; GrDrawText
 pop ds
 pop si
 pop di
 ret

s_iname: db 'Translator',0
s_iver:  db 'Version 1.2',0
s_icopy: db '2026 ',0xA9,' by M',0x9A,'llerjaner',0
s_iauth: db 'Johannes M',0x9A,'ller, Syhra',0
s_irich: db 0xA9,' Frank Richter, TU Chemnitz',0
%ifdef ENGLISH
s_idesc: db 'English ',0xD0,' German dictionary',0
s_idict: db 'Dictionary: Ding / BEOLINGUS',0
s_igpl:  db 'GNU GPL version 2 or later',0
s_istand: db 'Data: ',0
s_inofile: db 'TRANSLAT.DAT is missing',0
%else
s_idesc: db 'W',0x9A,'rterbuch Deutsch ',0xD0,' Englisch',0
s_idict: db 'W',0x9A,'rterbuch: Ding / BEOLINGUS',0
s_igpl:  db 'GNU GPL Version 2 oder sp',0x8A,'ter',0
s_istand: db 'Datenstand: ',0
s_inofile: db 'TRANSLAT.DAT fehlt',0
%endif

menu_copy:
 cmp word [V_BSEG],0
 je .r
 mov word [V_MODE],0
 call copy_results
 call repaint
.r:
 retf

; the results as text to the clipboard: one line per result,
; head word TAB translation (the NULs become CRs for the copy)
copy_results:
 cmp word [V_NRES],0
 je .r
 mov es,[V_BSEG]
 mov cx,[V_RESEND]
 sub cx,K_RES
 dec cx                           ; without the last NUL
 jcxz .r
 push cx
 mov al,0
 mov ah,13
 call .swap
 pop cx
 push ds
 mov ds,[V_BSEG]
 mov si,K_RES
 mov dx,s_clipname
 call g1_clip_text
 pop ds
 pushf
 mov al,13
 mov ah,0
 call .swap
 popf
 jc .r
 mov es,[V_BSEG]
 mov byte [es:K_COPIED],1
.r:
 ret
.swap:                            ; AL -> AH in the results
 mov es,[V_BSEG]
 mov si,K_RES
.sl:
 cmp si,[V_RESEND]
 jae .sd
 cmp [es:si],al
 jne .sn
 mov [es:si],ah
.sn:
 inc si
 jmp .sl
.sd:
 ret
s_clipname: db 'Translator',0

%include "g1clip.inc"

; ======================================================================
; strings
; ======================================================================
; copy NUL string CS:SI -> ES:DI (no terminator)
copy_cs:
 mov al,[cs:si]
 or al,al
 jz .d
 mov [es:di],al
 inc si
 inc di
 jmp copy_cs
.d:
 ret

; AX unsigned -> decimal at ES:DI
put_num:
 push bx
 push cx
 push dx
 mov cx,10
 xor bx,bx
.div:
 xor dx,dx
 div cx
 push dx
 inc bx
 or ax,ax
 jnz .div
.out:
 pop ax
 add al,'0'
 mov [es:di],al
 inc di
 dec bx
 jnz .out
 pop dx
 pop cx
 pop bx
 ret

%include "foldtab.inc"
%include "berkwidth.inc"
%include "bisonwidth.inc"
%include "logo.inc"

; widths of URW Sans bold (= Helvetica-Bold) in 1/1000 em, GEOS character set
wtab:
 dw 278,278,278,278,278,278,278,278,278,278,278,278,278,278,278,278
 dw 278,278,278,278,278,278,278,278,278,278,278,278,278,278,278,278
 dw 278,333,474,556,556,889,722,238,333,333,389,584,278,333,278,278
 dw 556,556,556,556,556,556,556,556,556,556,333,333,584,584,584,611
 dw 975,722,722,722,722,667,611,778,722,278,556,722,611,833,722,778
 dw 667,778,722,667,611,722,667,944,667,667,611,333,278,333,584,556
 dw 333,556,611,556,611,556,333,611,611,278,278,556,278,889,611,611
 dw 611,611,389,556,333,611,556,778,556,556,500,389,280,389,584,500
 dw 722,722,722,667,722,778,722,556,556,556,556,556,556,556,556,556
 dw 556,556,278,278,278,278,611,611,611,611,611,611,611,611,611,611
 dw 556,400,556,556,556,350,556,611,737,737,1000,333,333,500,1000,778
 dw 500,584,500,500,556,611,500,500,500,500,500,370,365,500,889,611
 dw 611,333,584,500,556,500,500,556,556,1000,500,722,722,778,1000,944
 dw 556,1000,500,500,278,278,584,500,556,667,167,556,333,333,611,611
 dw 556,278,278,500,1000,722,667,722,667,667,278,278,278,278,778,778
 dw 500,778,722,722,722,278,333,333,333,333,333,333,333,333,333,333

; widths of URW Sans regular (= Helvetica)
wtab_r:
 dw 278,278,278,278,278,278,278,278,278,278,278,278,278,278,278,278
 dw 278,278,278,278,278,278,278,278,278,278,278,278,278,278,278,278
 dw 278,278,355,556,556,889,667,191,333,333,389,584,278,333,278,278
 dw 556,556,556,556,556,556,556,556,556,556,278,278,584,584,584,556
 dw 1015,667,667,722,722,667,611,778,722,278,500,667,556,833,722,778
 dw 667,778,722,667,611,722,667,944,667,667,611,278,278,278,469,556
 dw 333,556,556,500,556,556,278,556,556,222,222,500,222,833,556,556
 dw 556,556,333,500,278,556,500,722,500,500,500,334,260,334,584,500
 dw 667,667,722,667,722,778,722,556,556,556,556,556,556,500,556,556
 dw 556,556,278,278,278,278,556,556,556,556,556,556,556,556,556,556
 dw 556,400,556,556,556,350,537,611,737,737,1000,333,333,500,1000,778
 dw 500,584,500,500,556,556,500,500,500,500,500,370,365,500,889,611
 dw 611,333,584,500,556,500,500,556,556,1000,500,667,667,778,1000,944
 dw 556,1000,333,333,222,222,584,500,500,667,167,556,333,333,500,500
 dw 556,278,222,333,1000,667,667,667,667,667,278,278,278,278,778,778
 dw 500,778,722,722,722,278,333,333,333,333,333,333,333,333,333,333

G1_FINISH
