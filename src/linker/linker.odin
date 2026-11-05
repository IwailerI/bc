#+private
package linker

Header64 :: struct #packed {
	magic:       [4]byte,
	bitness:     u8,
	endianness:  u8,
	elf_version: u8,
	abi:         u8,
	abi_version: u8,
}
