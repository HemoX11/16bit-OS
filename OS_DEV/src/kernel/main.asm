org 0x0   ;Start address of bootloader 
bits  16 	;16 bit bootloader


%define ENDL 0x0d , 0x0A 
_start:
	mov si , msg_hello
	call puts 

.halt:
	cli 
	hlt 





puts:
	push si 
	push ax 
	push bx 
.loop:
	lodsb
	or al , al 
	jz .done 

	mov ah , 0x0E
	mov bh , 0 
	int 0x10 

	jmp .loop

.done:
	pop bx 
	pop ax 
	pop si 
	ret 

msg_hello:		db "HELLO TS IS MY KERNEL !!" , ENDL , 0 