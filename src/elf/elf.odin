package elf

File :: struct {
	using header:    Header,
	sections:        []Section,
	program_headers: []ProgramHeader,
}

Header :: struct {
	os_abi:      EIOSABI,
	abi_version: byte,
	type:        EType,
	machine:     EMachine,
	version:     u32,
	entry:       u64,
	flags:       u32,
}

Section :: struct {
	name:       string,
	type:       SHType,
	flags:      bit_set[SHFlag;u64le],
	addr:       u64,
	link:       u32,
	info:       u32,
	addr_align: u64,
	ent_size:   u64,
	size:       u64,
	data:       []byte `fmt:"-"`,
	rela:       []Rela64, // only set when type == .RELA
	symtab:     []Symbol, // only set when type == .SYMTAB
}

ProgramHeader :: struct {
	type:  PType,
	flags: bit_set[PFlag],
	vaddr: u64,
	paddr: u64,
	memsz: u64,
	align: u64,
	data:  []byte `fmt:"-"`,
}
