#+build !windows
package galerietool

import toolbox "gt:toolbox"

prepare_warp :: proc(_: toolbox.Project) -> bool { return true }
