#+feature dynamic-literals

package uci_builder

import engs "../engines"
import "../uci"

engines := map[string]uci.Engine {
    "example" = engs.EXAMPLE_ENGINE,
    "random"  = engs.RANDOM_ENGINE,
}

ENGINE :: #config(ENGINE, "")

main :: proc() {
    when ENGINE == "" {
        panic("No engine has been selected during build. Rebuild with -define:ENGINE=SomeEngineName")
    } else {
        engine, ok := engines[ENGINE]; if !ok {
            panic("A nonexistent engine has been selected during build. Rebuild with -define:ENGINE=SomeEngineName")
        }

        uci.run_engine(engine)
    }
}
