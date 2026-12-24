// Command check scans a folder and converts the result, through the Syft entry points a
// program that embeds it uses. patched/update.sh inspects how it links; the output itself is not compared.
package main

import (
	"bytes"
	"context"
	"fmt"
	"os"

	"github.com/anchore/syft/syft"
	"github.com/anchore/syft/syft/format"
	_ "modernc.org/sqlite"
)

func run(path string) error {
	ctx := context.Background()
	src, err := syft.GetSource(ctx, path, nil)
	if err != nil {
		return err
	}
	defer src.Close()
	s, err := syft.CreateSBOM(ctx, src, syft.DefaultCreateSBOMConfig())
	if err != nil {
		return err
	}
	encoders := format.NewEncoderCollection(format.Encoders()...)
	for _, name := range []string{"cyclonedx-json", "spdx-json"} {
		out, err := format.Encode(*s, encoders.GetByString(name))
		if err != nil {
			return err
		}
		if _, _, _, err := format.Decode(bytes.NewReader(out)); err != nil {
			return err
		}
		fmt.Println(name, len(out))
	}
	return nil
}

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: check <folder>")
		os.Exit(2)
	}
	if err := run(os.Args[1]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
