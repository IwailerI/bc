package ir

unit_destroy :: proc(tu: TranslationUnit) {
	for d in tu.data {
		delete(d.data)
	}

	for e in tu.external {
		delete(e.name)
	}

	for f in tu.funcs {
		delete(f.args)
		delete(f.locals)

		for block in f.blocks {
			for instr in block.data {
				c := instr.(Call) or_continue
				delete(c.args)
			}
			delete(block.data)
		}
		delete(f.blocks)
	}

	delete(tu.data)
	delete(tu.external)
	delete(tu.funcs)
}
