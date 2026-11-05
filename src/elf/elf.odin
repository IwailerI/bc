package elf

File :: struct {
	header:          Header,
	sections:        []Section,
	program_headers: []ProgramHeader,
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
	data:       []byte `fmt:"-"`,
	rela:       []Rela64, // only set when type == .RELA
}

ProgramHeader :: struct {
	type:  PType,
	flags: bit_set[PFlag;u32le],
	vaddr: u64,
	paddr: u64,
	memsz: u64,
	align: u64,
	data:  []byte `fmt:"-"`,
}
