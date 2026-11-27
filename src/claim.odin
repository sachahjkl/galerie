package galerie

// A new file's name, claimed before it is written (src/md/features/export.md): an export, a paste, a drawn copy and a
// rename never write over a file. A look (os.exists) then a write left a moment where another program's file, or
// another write of galerie's, took the name and was then replaced.

import "core:os"
import base "gt:base"

// `path` created empty and exclusively (O_EXCL; CREATE_NEW on Windows): true when it did not exist and is now galerie's.
// The caller writes over it (fsx.write_atomic) or renames a file over it, and removes it when that fails.
claim_name :: proc(path: string, loc := #caller_location) -> bool {
	base.blocking("galerie.claim_name", loc)
	f, err := os.open(path, {.Write, .Create, .Excl})
	if err != nil { return false }
	os.close(f)
	return true
}
