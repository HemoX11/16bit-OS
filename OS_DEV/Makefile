ASM=nasm   #variables
SRC_DIR=src
BUILD_DIR=build

$(BUILD_DIR)/main_floppy.img: $(BUILD_DIR)/main.bin #generating a floppy image file from main.bin file 
	cp $(BUILD_DIR)/main.bin $(BUILD_DIR)/main_floppy.img #copy main.bin file 
	truncate -s 1440k $(BUILD_DIR)/main_floppy.img #changes size same a traditional floppy 

$(BUILD_DIR)/main.bin: $(SRC_DIR)/main.asm            #generating the main.bin file from the main.asm file in src dir
	$(ASM)  $(SRC_DIR)/main.asm -f bin -o $(BUILD_DIR)/main.bin #assembling the asm file 
