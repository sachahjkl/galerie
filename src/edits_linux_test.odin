package galerie

import "core:fmt"
import "core:os"
import "core:testing"
import "gt:testkit"

// A turn written through a link writes the file it names (the link stays a link, a relative one too) and keeps the
// file's permissions.
@(test)
a_file_is_written_through_its_link_with_its_permissions :: proc(t: ^testing.T) {
	dir := testkit.temp_folder(t, "galerie-write")
	real := fmt.tprintf("%s/photo.jpg", dir)
	link := fmt.tprintf("%s/link.jpg", dir)
	testing.expect(t, os.write_entire_file(real, transmute([]u8)string("before")) == nil)
	mode := os.Permissions{.Read_User, .Write_User, .Read_Group}   // (0o640)
	testing.expect(t, os.chmod(real, mode) == nil)
	testing.expect(t, os.symlink("photo.jpg", link) == nil)

	testing.expect(t, write_beside(link, transmute([]u8)string("after")))
	lfi, _ := os.lstat(link, context.temp_allocator)
	testing.expect_value(t, lfi.type, os.File_Type.Symlink)
	data, _ := os.read_entire_file_from_path(real, context.temp_allocator)
	testing.expect_value(t, string(data), "after")
	fi, _ := os.stat(real, context.temp_allocator)
	testing.expect_value(t, fi.mode, mode)
	// (nothing left beside it)
	infos, _ := os.read_all_directory_by_path(dir, context.temp_allocator)
	testing.expect_value(t, len(infos), 2)
}
