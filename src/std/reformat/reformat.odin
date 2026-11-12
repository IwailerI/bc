package reformat

import "core:flags"
import "core:fmt"
import "core:log"
import "core:os"
import "core:relative"

import "src:elf"

args: struct {
	input: ^os.File `args:"pos=0,file=r" usage:"Input file"`,
}

main :: proc() {
	context.logger = log.create_console_logger(ident = "reformat elf")

	flags.parse_or_exit(&args, os.args)
	if args.input == nil {
		args.input = os.stdin
	}

	data, err := os.read_entire_file(args.input, context.allocator)
	if err != nil {
		log.panicf("reading input file: %v", err)
	}

	f := elf.parse(data)

	fmt.printfln("%#w", f)

	found_types: map[elf.RelaType]bool

	found_type_flags: map[struct {
		type: elf.SHType,
		flag: bit_set[elf.SHFlag;u64le],
	}]string

	for section in f.sections {
		found_type_flags[{section.type, section.flags}] = section.name
		for rel in section.rela {
			found_types[rel.type] = true
		}
	}

	fmt.printfln("found relacation types: %#w", found_types)
	fmt.printfln("found section types: %#w", found_type_flags)

	for section in f.sections {
		if len(section.symtab) == 0 {
			continue
		}
		fmt.printfln("section %s", section.name)
		for sym in section.symtab {
			fmt.printfln("%w", sym)
		}
	}
}
