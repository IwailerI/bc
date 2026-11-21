package runner

import "core:crypto/sha2"
import "core:io"
import "core:os"
import "core:path/filepath"

run_test :: proc(testdir, cachedir: string) {
	name := filepath.base(testdir)

	judge, err := filepath.join({testdir, "source.b"})
	assert(err == nil)

}

file_sha25 :: proc(fname: string) -> (res: [sha2.DIGEST_SIZE_256]byte, err: os.Error) {
	SIZE :: 4 << 10

	f := os.open(fname) or_return
	defer os.close(f)

	buf := make([]byte, SIZE)

	ctx: sha2.Context_256
	sha2.init_256(&ctx)

	for {
		n, e := os.read(f, buf)
		sha2.update(&ctx, buf[:n])

		if err == .EOF {
			break
		} else if err != nil {
			sha2.final(&ctx, res[:])
			return res, err
		}
	}

	sha2.final(&ctx, res[:])
	os.close(f) or_return

	return res, nil
}
