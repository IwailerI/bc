package optimization

import "src:ir"

optimize :: proc(tu: ^ir.TranslationUnit) {
	for &func in tu.funcs {
		for constant_fold(&func) {  }
	}
}
