org 0x7C00   ;Start address of bootloader 
bits  16 	;16 bit bootloader


%define ENDL 0x0d , 0x0A 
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
	mov si , msg_hello
	call puts 

	hlt    ;halt the cpu 
.halt:
	jmp .halt    	;halt function 	
msg_hello: db "HELLO SON ! ! " , ENDL , 0 

times 510 - ($-$$) db 0 	;minus the size of code and fill other space with 0 	
dw 0AA55h   ;boot signature 55 AA 
