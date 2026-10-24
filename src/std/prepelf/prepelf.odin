package prepelf

EIClass :: enum u8 {
	BITS32 = 1,
	BITS64 = 2,
}

EIData :: enum u8 {
	LITTLE_ENDIAN = 1,
	BIG_ENDIAN    = 2,
}

EIOSABI :: enum u8 {
	SYSTEM_V,
	HP_UX,
	NET_BSD,
	LINUX,
	GNU_HURD,
	SOLARIS,
	AIX,
	IIRIX,
	FREE_BSD,
	TRU64,
	NOVELL_MODESTO,
	OPEN_BSD,
	OPEN_VMS,
	NONSTOP_KERNEL,
	AROS,
	FENIX_OS,
	NUX_CLOUD_ABI,
	OPEN_VOS,
}

EType :: enum u16le {
	NONE,
	REL,
	EXEC,
	DYN,
	CORE,
}

EMachine :: enum u16le {
	X86    = 0x3,
	ARM    = 0x28,
	AMD64  = 0x3e,
	RISV_V = 0xf3,
}

Header64le :: struct #packed {
	mag:           [4]u8,
	class:         EIClass,
	data:          EIData,
	ei_version:    u8,
	osabi:         EIOSABI,
	abiversioni:   u8,
	_:             [7]u8,
	type:          EType,
	machine:       EMachine,
	versioin:      u32le,
	entrypoint:    u64le,
	ph_offset:     u64le,
	sh_offset:     u64le,
	flags:         u32le,
	eh_size:       u16le,
	ph_entry_size: u16le,
	ph_num:        u16le,
	sh_entry_size: u16le,
	sh_num:        u16le,
	sh_str_idx:    u16le,
}

#assert(size_of(Header64le) == 0x40)

main :: proc() {

}
