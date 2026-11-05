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

	for section in f.sections {
		for rel in section.rela {
			found_types[rel.type] = true
		}
	}

	fmt.printfln("found relacation types: %#w", found_types)
}
