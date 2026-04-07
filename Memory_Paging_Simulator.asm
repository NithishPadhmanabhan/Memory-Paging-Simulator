org 100h

jmp main

    memory_size         dw 128
    physical_memory     dw 64
    page_size           db 16

    logical_addresses   dw 35, 18, 50, 85, 18, 112, 44, 7,11,17
    n                   dw 10

    page_table          db 8 dup(255)
    frame_to_page       db 4 dup(255)

    lru_order           db 255, 255, 255, 255
    num_frames          db 4
    frames_used         db 0

    crlf                db 13,10,'$'
    msg_header          db 13,10,"====================================="
                        db 13,10,"    MEMORY PAGING SIMULATOR "
                        db 13,10,"=====================================$"
    msg_sys_info        db 13,10,"System Info: Virtual=128B  Physical=64B  Page=16B  Frames=4$"
    msg_separator       db 13,10,"-------------------------------------$"
    msg_logical         db 13,10,"Requesting Logical Address: $"
    msg_split           db 13,10,"  -> Virtual Page: $"
    msg_offset          db ", Offset: $"
    msg_fault           db 13,10,"  -> [PAGE FAULT] $"
    msg_evict           db 13,10,"     Evicting VPage $"
    msg_evict2          db " from Frame $"
    msg_alloc           db 13,10,"     Allocated Frame: $"
    msg_hit             db 13,10,"  -> [PAGE HIT]   Found in Frame: $"
    msg_calc            db 13,10,"  -> Physical Address = (Frame $"
    msg_calc2           db " * 16) + $"
    msg_calc3           db " = $"
    msg_table_header    db 13,10,13,10,"--- Active Page Table ---",13,10,'$'
    msg_vpage           db " VPage $"
    msg_frame           db " -> Frame $"
    msg_lru_tag         db " [LRU]$"
    msg_crlf            db 13,10,'$'

main proc
    lea dx, msg_header
    mov ah, 09h
    int 21h
    lea dx, msg_sys_info
    mov ah, 09h
    int 21h

    mov si, 0
    mov cx, n

process_loop:
    push cx

    lea dx, msg_separator
    mov ah, 09h
    int 21h

    lea dx, msg_logical
    mov ah, 09h
    int 21h
    mov ax, logical_addresses[si]
    call print_number

    mov ax, logical_addresses[si]
    mov dx, 0
    mov dl, page_size
    div dl

    mov bl, al
    mov bh, ah

    lea dx, msg_split
    mov ah, 09h
    int 21h
    mov al, bl
    mov ah, 0
    call print_number

    lea dx, msg_offset
    mov ah, 09h
    int 21h
    mov al, bh
    mov ah, 0
    call print_number

    mov di, 0
    mov dl, bl
    mov dh, 0
    mov di, dx
    mov cl, page_table[di]
    cmp cl, 255
    jne page_hit

    lea dx, msg_fault
    mov ah, 09h
    int 21h

    mov al, frames_used
    cmp al, num_frames
    jl  allocate_free_frame

    mov al, num_frames
    mov ah, 0
    dec ax
    mov di, ax
    mov al, lru_order[di]

    mov di, 0
    mov dl, al
    mov dh, 0
    mov di, dx
    mov ch, frame_to_page[di]

    lea dx, msg_evict
    mov ah, 09h
    int 21h
    mov ah, 0
    mov al, ch
    call print_number

    lea dx, msg_evict2
    mov ah, 09h
    int 21h

    mov al, num_frames
    mov ah, 0
    dec ax
    mov di, ax
    mov al, lru_order[di]
    mov ah, 0
    call print_number

    mov di, 0
    mov dl, ch
    mov dh, 0
    mov di, dx
    mov page_table[di], 255

    mov al, num_frames
    mov ah, 0
    dec ax
    mov di, ax
    mov cl, lru_order[di]

    mov di, 0
    mov dl, cl
    mov dh, 0
    mov di, dx
    mov frame_to_page[di], 255

    jmp install_mapping

allocate_free_frame:
    mov di, 0
find_free:
    mov al, frame_to_page[di]
    cmp al, 255
    je  free_found
    inc di
    jmp find_free
free_found:
    mov ax, di
    mov cl, al
    inc frames_used

install_mapping:
    mov di, 0
    mov dl, bl
    mov dh, 0
    mov di, dx
    mov page_table[di], cl

    mov di, 0
    mov dl, cl
    mov dh, 0
    mov di, dx
    mov frame_to_page[di], bl

    call push_mru

    lea dx, msg_alloc
    mov ah, 09h
    int 21h
    mov al, cl
    mov ah, 0
    call print_number
    jmp calculate_physical

page_hit:
    lea dx, msg_hit
    mov ah, 09h
    int 21h
    mov al, cl
    mov ah, 0
    call print_number

    call push_mru

calculate_physical:
    push ax
    push bx
    push cx

    lea dx, msg_calc
    mov ah, 09h
    int 21h
    mov al, cl
    mov ah, 0
    call print_number

    lea dx, msg_calc2
    mov ah, 09h
    int 21h
    mov al, bh
    mov ah, 0
    call print_number

    lea dx, msg_calc3
    mov ah, 09h
    int 21h

    pop cx
    pop bx
    pop ax

    mov al, cl
    mul page_size
    add al, bh
    mov ah, 0
    call print_number

    call print_page_table

    add si, 2
    pop cx
    dec cx
    jnz process_loop

    mov ah, 4ch
    int 21h
main endp

push_mru proc
    push ax
    push bx
    push si
    push di

    mov si, 0
    mov dl, num_frames
    mov dh, 0
    mov bx, 0

scan_lru:
    cmp si, dx
    jge insert_front
    mov al, lru_order[si]
    cmp al, cl
    je  found_pos
    inc si
    jmp scan_lru

found_pos:
    mov bx, si
shift_left:
    mov ax, bx
    inc ax
    cmp ax, dx
    jge insert_front
    mov al, lru_order[bx+1]
    mov lru_order[bx], al
    inc bx
    jmp shift_left

insert_front:
    mov al, num_frames
    mov ah, 0
    dec ax
    mov di, ax

shift_right:
    cmp di, 0
    jl  done_shift
    je  place_zero
    mov ax, di
    dec ax
    mov bx, ax
    mov al, lru_order[bx]
    mov lru_order[di], al
    dec di
    jmp shift_right

place_zero:
done_shift:
    mov lru_order[0], cl

    pop di
    pop si
    pop bx
    pop ax
    ret
push_mru endp

print_page_table proc
    push ax
    push bx
    push cx
    push dx
    push di

    lea dx, msg_table_header
    mov ah, 09h
    int 21h

    mov al, num_frames
    mov ah, 0
    mov cx, ax
    mov di, 0

lru_loop:
    mov al, lru_order[di]
    cmp al, 255
    je  skip_slot

    mov bl, al

    lea dx, msg_vpage
    mov ah, 09h
    int 21h

    push di
    mov dl, bl
    mov dh, 0
    mov bx, dx
    mov al, frame_to_page[bx]
    mov ah, 0
    call print_number
    pop di

    lea dx, msg_frame
    mov ah, 09h
    int 21h

    mov al, bl
    mov ah, 0
    call print_number

    mov al, frames_used
    mov ah, 0
    dec ax
    mov bx, di
    cmp bx, ax
    jne no_lru_tag

    lea dx, msg_lru_tag
    mov ah, 09h
    int 21h
    jmp after_tag

no_lru_tag:
    lea dx, msg_crlf
    mov ah, 09h
    int 21h

after_tag:
skip_slot:
    inc di
    loop lru_loop

    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret
print_page_table endp

print_number proc
    push ax
    push bx
    push cx
    push dx

    mov cx, 0
    mov bx, 10

div_loop:
    mov dx, 0
    div bx
    push dx
    inc cx
    cmp ax, 0
    jne div_loop

print_digits:
    pop dx
    add dl, 30h
    mov ah, 02h
    int 21h
    loop print_digits

    pop dx
    pop cx
    pop bx
    pop ax
    ret
print_number endp

end main
