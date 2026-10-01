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
bdb_head:							dw 2 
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
	jmp main
;PRINTS ON SCREEN 
; params : ds:si 
puts:
	push si ;pushing register that will get modified 
	push ax 
	
.loops: 
	lodsb         ;loads next char in al(lower 8 bit of AX)
	or al , al ;check for null bytes 
	jz .done  
	

	mov ah , 0x0e  ;this will call bios interrupt 
	int 0x10
	jmp .loops
.done:
	pop ax 
	pop si 
	ret 
	
main:
	;setting up data segment 
	mov ax , 0 
	mov ds , ax 
	mov es , ax 
	;Stack 
	mov ss , ax 
        mov sp , 0x7C00
	;read to something from floppy disk 
	mov [ebr_drive_number] , dl 
	mov ax , 1 
	mov cl , 1 
	mov bx , 0x7E00
	call disk_read
	mov si , msg_hello
	call puts 
	cli
	hlt    ;halt the cpu 

floppy_error:
	mov si , msg_read_failed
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
lbs_to_chs:
	push ax 
	push dx 
	xor dx , dx  ;dx =0  
	div word [bdb_sector_per_track]   ;dividing sector per trck ax = LBA/seco pet track 
	inc dx    

	mov cx , dx ;cx = sector 

	xor dx , dx  ;dx =0 [second division]
	div word [bdb_head] ; upperdivison / head = ax and remainder in dx 
	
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
msg_hello: 				db "HELLO SON ! ! " , ENDL , 0 
msg_read_failed:		db "READ FROM DISK FAILED " , ENDL , 0 	
times 510 - ($-$$) db 0 	;minus the size of code and fill other space with 0 	
dw 0AA55h   ;boot signature 55 AA 
