org 100h
jmp start

; ---------------- constants ----------------
W       equ 30
H       equ 18
MAXLEN  equ 120

; ---------------- data ----------------
dir     db 1            ; 0=up 1=right 2=down 3=left
len     db 5
foodx   db 10
foody   db 8
tick    db 0
quitf   db 0

snakeX  times MAXLEN db 0
snakeY  times MAXLEN db 0

msgOver db 'GAME OVER! Press any key...',0
msgQuit db 'Press Q to quit',0

; ---------------- bios helpers ----------------
set_cursor:             ; DH=row DL=col
    mov ah,02h
    mov bh,00h
    int 10h
    ret

putc:                   ; AL=char
    mov ah,0Eh
    mov bh,00h
    mov bl,07h
    int 10h
    ret

print0:                 ; DS:SI -> 0-terminated
.p:
    lodsb
    test al,al
    jz .d
    call putc
    jmp .p
.d:
    ret

cls:
    mov ax,0003h
    int 10h
    ret

; draw char in game cell x=DL y=DH (1..W / 1..H)
cell:
    inc dl
    inc dh
    call set_cursor
    call putc
    ret

; ---------------- game ----------------
init:
    ; DS=CS
    push cs
    pop ds

    call cls

    ; snake starts horizontal
    mov byte [snakeX+0],15
    mov byte [snakeY+0],9
    mov byte [snakeX+1],14
    mov byte [snakeY+1],9
    mov byte [snakeX+2],13
    mov byte [snakeY+2],9
    mov byte [snakeX+3],12
    mov byte [snakeY+3],9
    mov byte [snakeX+4],11
    mov byte [snakeY+4],9
    ret

draw_border:
    ; top & bottom
    mov dl,0
.tb:
    mov dh,0
    mov al,'#'
    call set_cursor
    call putc

    mov dh,H+1
    call set_cursor
    call putc

    inc dl
    cmp dl,W+1
    jbe .tb

    ; left & right
    mov dh,1
.lr:
    mov dl,0
    mov al,'#'
    call set_cursor
    call putc

    mov dl,W+1
    call set_cursor
    call putc

    inc dh
    cmp dh,H
    jbe .lr

    ; quit hint
    mov dh,H+3
    mov dl,2
    call set_cursor
    mov si,msgQuit
    call print0
    ret

clear_inside:
    mov dh,1
.r:
    mov dl,1
.c:
    call set_cursor
    mov al,' '
    call putc
    inc dl
    cmp dl,W
    jbe .c
    inc dh
    cmp dh,H
    jbe .r
    ret

draw_scene:
    call clear_inside

    ; food
    mov dl,[foodx]
    mov dh,[foody]
    mov al,'*'
    call cell

    ; snake
    xor si,si
    mov cl,[len]
.loop:
    mov dl,[snakeX+si]
    mov dh,[snakeY+si]
    cmp si,0
    jne .body
    mov al,'@'
    jmp .plot
.body:
    mov al,'o'
.plot:
    call cell
    inc si
    dec cl
    jnz .loop
    ret

read_input:
    mov ah,01h
    int 16h
    jz .done

    mov ah,00h
    int 16h
    cmp al,'q'
    je .q
    cmp al,'Q'
    je .q

    cmp ah,48h
    jne .r
    mov al,[dir]
    cmp al,2
    je .done
    mov byte [dir],0
    ret
.r:
    cmp ah,4Dh
    jne .d
    mov al,[dir]
    cmp al,3
    je .done
    mov byte [dir],1
    ret
.d:
    cmp ah,50h
    jne .l
    mov al,[dir]
    cmp al,0
    je .done
    mov byte [dir],2
    ret
.l:
    cmp ah,4Bh
    jne .done
    mov al,[dir]
    cmp al,1
    je .done
    mov byte [dir],3
    ret
.q:
    mov byte [quitf],1
.done:
    ret

move_snake:
    ; shift tail
    xor ax,ax
    mov al,[len]
    dec al
    mov si,ax
.s:
    cmp si,0
    je .head
    mov bl,[snakeX+si-1]
    mov [snakeX+si],bl
    mov bl,[snakeY+si-1]
    mov [snakeY+si],bl
    dec si
    jmp .s

.head:
    mov al,[snakeX]
    mov bl,[snakeY]
    mov ah,[dir]

    cmp ah,0
    jne .mr
    dec bl
    jmp .st
.mr:
    cmp ah,1
    jne .md
    inc al
    jmp .st
.md:
    cmp ah,2
    jne .ml
    inc bl
    jmp .st
.ml:
    dec al
.st:
    mov [snakeX],al
    mov [snakeY],bl
    ret

check_dead:             ; AL=1 dead, 0 alive
    mov al,[snakeX]
    mov bl,[snakeY]

    cmp al,1
    jb .dead
    cmp al,W
    ja .dead
    cmp bl,1
    jb .dead
    cmp bl,H
    ja .dead

    ; self
    mov cl,[len]
    dec cl
    jz .alive
    mov si,1
.self:
    mov dl,[snakeX+si]
    cmp dl,al
    jne .n
    mov dl,[snakeY+si]
    cmp dl,bl
    je .dead
.n:
    inc si
    dec cl
    jnz .self

.alive:
    xor al,al
    ret
.dead:
    mov al,1
    ret

new_food:
    ; DOS time ticks for pseudo random
    mov ah,2Ch
    int 21h              ; CH CL DH DL
    mov al,dl
    xor ah,ah
    mov bl,W
    div bl
    mov [foodx],ah
    inc byte [foodx]

    mov al,dh
    xor ah,ah
    mov bl,H
    div bl
    mov [foody],ah
    inc byte [foody]
    ret

check_food:
    mov al,[snakeX]
    cmp al,[foodx]
    jne .no
    mov al,[snakeY]
    cmp al,[foody]
    jne .no

    ; grow
    mov al,[len]
    cmp al,MAXLEN-1
    jae .nf
    inc byte [len]
.nf:
    call new_food
.no:
    ret

delay:
    mov cx,700
.d1:
    mov dx,350
.d2:
    dec dx
    jnz .d2
    loop .d1
    ret

game_over:
    mov dh,H+4
    mov dl,2
    call set_cursor
    mov si,msgOver
    call print0
    mov ah,00h
    int 16h
    ret

start:
    call init
    call draw_border
    call new_food
    call draw_scene

main:
    call delay
    call read_input

    cmp byte [quitf],1
    je exit

    call move_snake
    call check_dead
    cmp al,1
    je dead

    call check_food
    call draw_scene
    jmp main

dead:
    call game_over

exit:
    mov ax,4C00h
    int 21h