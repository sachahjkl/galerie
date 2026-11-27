package galerie

import "core:fmt"
import "core:strings"
import "core:testing"

// Every preference of galerie's own has its line in docs/configuration.md.
@(test)
every_preference_is_documented :: proc(t: ^testing.T) {
	doc :: #load("../docs/configuration.md", string)
	for d in PREF_DEFS {
		testing.expectf(t, strings.contains(doc, fmt.tprintf("| `%s` |", d.name)), "docs/configuration.md has no line for %s", d.name)
	}
}

// The choices' names the program reads are the settings' values.
@(test)
the_choices_are_the_names_read :: proc(t: ^testing.T) {
	for d in PREF_DEFS {
		switch d.name {
		case SORT_PREF:     for c, i in d.choices { testing.expect_value(t, c, SORT_NAMES[Sort(i)]) }
		case BACKDROP_PREF: for c, i in d.choices { testing.expect_value(t, c, BACKDROP_NAMES[Backdrop(i)]) }
		}
	}
}
