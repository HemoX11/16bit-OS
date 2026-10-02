org 0x7C00   ;Start address of bootloader 
bits  16 	;16 bit bootloader


%define ENDL 0x0d , 0x0A 

;FAT12 
jmp short _start
nop

bdb_oem:							db 'MSWIN4.1'   ;8bytes
bdb_bytes_per_sector: 				dw 512
bdb_sector_per_cluster: 			db 1 
bdb_reserved_sectors:				dw 1
bdb_fat_count:						db 2 
bdb_dir_entries_count:				dw 0E0H
bdb_total_sectors:					dw 2880
bdb_media_descriptor_type: 			db 0F0h
bdb_sector_per_fat:					dw 9 
bdb_sector_per_track:				dw 18
bdb_heads:							dw 2 
bdb_hidden_sector:					dd 0
bdb_large_sector_count:				dd 0

;extended boot sector 

ebr_drive_number:					db 0
									db 0
ebr_signature:						db 29h
ebr_volume_id:						db 12h , 32h , 56h , 78h
ebr_volume_label:					db 'LYSA OS    ' 
ebr_system_id:						db 'FAT12   '

;code here




_start:
	;setting up data segment 
	mov ax , 0 
	mov ds , ax 
	mov es , ax 
	;Stack 
	mov ss , ax 
    mov sp , 0x7C00
	push es 
	push word .after
	retf
.after:

	;read to something from floppy disk 
	mov [ebr_drive_number] , dl 

	;prints the loading message 

	mov si , msg_loading
	call puts 
	;read drive params (sector per track , head count )
	push es 
	mov ah , 08h
	int 13h
	jmp floppy_error
	pop es

	and cl , 0x3F	;remove two bytes 
	xor ch , ch      ;
	mov [bdb_sector_per_track] , cx   ;sector count 

	inc dh 
	mov [bdb_heads] , dh ;head count
	
	;Read fat root dir 

	mov ax , [bdb_sector_per_fat] 
	mov bl , [bdb_fat_count]
	xor bh , bh
	mul bx
	add ax , [bdb_reserved_sectors]
	push ax 

	mov ax , [bdb_sector_per_fat]
	shl ax , 5
	xor dh , dh 
	div word [bdb_bytes_per_sector]

	test dx , dx
	jz .root_dir_after
	inc ax 

.root_dir_after:
	mov cl , al 
	pop ax 
	mov dl , [ebr_drive_number]
	mov bx , buffer
	call disk_read

;search for kernel.bin

	xor bx , bx 
	mov di , buffer
.search_kernel:
	mov si , file_kernel_bin
	mov cx , 11
	push di 
	repe cmpsb
	pop di 
	je .found_kernel
	add di , 32 
	inc bx 
	cmp bx , [bdb_dir_entries_count]
	jl .search_kernel

;kernel found 
	jmp kernel_not_found_error

.found_kernel: 
	;di should have addresss of the entry
	mov ax , [di + 26]   ; first logical cluster 
	mov [kernel_cluster] , ax 

	;load fat12 from disk into memmory 

	mov ax , [bdb_reserved_sectors]
	mov bx , buffer
	mov cl , [bdb_sector_per_fat]
	mov dl , [ebr_drive_number]
	call disk_read

	; read kernel and process FAT chain 
	mov bx , [KERNEL_LOAD_SEGEMENT]
	mov es , bx 
	mov bx , KERNEL_LOAD_OFFSET

.load_kernel_loop:
	; Read next cluster 
	mov ax , [kernel_cluster]
	add ax , 31   ; its hardcoded offfset will work for 1.44mib floppy but not for other disk 

	mov cl , 1 
	mov dl , [ebr_drive_number]
	call disk_read


	add bx , [bdb_bytes_per_sector]     ; this will overflow if kernel file is over than 64 kib 		

	mov ax , [kernel_cluster]
	mov cx , 3 
	mul cx 
	mov cx , 2 
	div cx 
						;ax is the index of entry in FAT 
	mov si , buffer     
	mov si , ax 
	mov ax , [ds:si]  ; read entry from fat table at indedx ax 

	or dx , dx 
	jz .even
.odd:
	shr ax , 4 
	jmp .next_cluster_after

.even:
	and ax , 0x0FFF


.next_cluster_after:
	cmp ax , 0x0FF8              ;end of the chain 
	jae .read_finish

	mov [kernel_cluster] , ax 
	jmp .load_kernel_loop

.read_finish:
	;jmp to our kernel  
	mov dl , [ebr_drive_number]     ;boot device in dl 

	;set segment registers 
	mov ax , KERNEL_LOAD_SEGEMENT
	mov ds , ax 
	mov es , ax 
	jmp KERNEL_LOAD_SEGEMENT:KERNEL_LOAD_OFFSET
	jmp wait_key_and_reboot   ;should never happen

	cli
	hlt    ;halt the cpu 

floppy_error:
	mov si , msg_read_failed
	call puts
	jmp wait_key_and_reboot
kernel_not_found_error:
	mov si , msg_kernel_not_found 
	call puts
	jmp wait_key_and_reboot
wait_key_and_reboot:
	mov ah , 0 
	int 16h
	jmp 0FFFFh:0
	hlt

.halt:
	cli
	hlt    	;halt function 

;Disk routine 
;ax = lba addresss 
;dx = remainder 

puts:
    ; save registers we will modify
    push si
    push ax
    push bx

.loop:
    lodsb               ; loads next character in al
    or al, al           ; verify if next character is null?
    jz .done

    mov ah, 0x0E        ; call bios interrupt
    mov bh, 0           ; set page number to 0
    int 0x10

    jmp .loop

.done:
    pop bx
    pop ax
    pop si    
    ret
	
lbs_to_chs:
	push ax 
	push dx 
	xor dx , dx  ;dx =0  
	div word [bdb_sector_per_track]   ;dividing sector per trck ax = LBA/seco pet track 
	inc dx    

	mov cx , dx ;cx = sector 

	xor dx , dx  ;dx =0 [second division]
	div word [bdb_heads] ; upperdivison / head = ax and remainder in dx 
	
	mov dh , dl 
	mov ch , al 
	shl ah , 6 
	or cl  , ah

	pop ax 
	mov dl , al 
	pop ax 
	ret

;Reads from the disk 
; ax = lba addr 
;cl = no. of sec to be read 
; dl =  drive number 
;es:bx = point to the memmory loc where data is getting stored

disk_read:
	push ax 
	push bx 
	push cx
	push dx
	push di 

	push cx 
	call lbs_to_chs
	pop ax 

	mov ah , 02h
	mov di , 3 
.retry:
	pusha
	stc 
	int 13h
	jnc done
	
	popa 
	call disk_reset
	dec di 
	test di , di 
	jnz .retry
.fail:
	jmp floppy_error
done:
	popa 

	pop di
	pop dx 
	pop cx
	pop bx
	pop ax
	ret
disk_reset:
	pusha
	mov ah , 0 
	int 13h 
	jc floppy_error
	popa
	ret
msg_loading: 				db "Loading..." , ENDL , 0 
msg_read_failed:			db "READ FROM DISK FAILED " , ENDL , 0 	
msg_kernel_not_found:		db "Kernel.bin file not found !!", ENDL , 0 
file_kernel_bin:			db "KERNEL   BIN"
kernel_cluster:				dw 0 

KERNEL_LOAD_SEGEMENT		equ 0x2000
KERNEL_LOAD_OFFSET 			equ  0 
times 510 - ($-$$) db 0 	;minus the size of code and fill other space with 0 	
dw 0AA55h   ;boot signature 55 AA 

buffer:

