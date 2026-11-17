// Command engine is the r3mac manifest grading/engine CLI.
// See engine.CLI for usage.
package main

import (
	"os"

	"r3mac-learner-hub/engine-go"
)

func main() {
	os.Exit(engine.CLI(os.Args[1:]))
}
