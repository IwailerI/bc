package serde

import "base:intrinsics"
import "base:runtime"
import "core:encoding/json"
import "core:io"
import "core:reflect"

EncodeProc :: #type proc(e: ^Encoder, ptr: rawptr) -> bool

WireType :: enum {
	UINT,
	BYTES,
	SEQUENCE,
	SPARSE_SEQUENCE,
}

WireTypeMarker :: bit_field u8 {
	t:        WireType | 2,
	is_small: bool     | 1,
	num:      u8       | 5,
}

Encoder :: struct {
	w:   io.Write_Closer,
	n:   int,
	err: io.Error,
}

write_wire_int :: proc(w: io.Writer, t: WireType, val: u64) -> (int, io.Error) {
	buf: [dynamic; 9]byte

	if val <= 0x1f {
		append(&buf, transmute(byte)WireTypeMarker{t = t, is_small = true, num = byte(val)})
	} else {
		resize(&buf, 9)
		n: uint
		for n = 0; val >> (n * 8) > 0; n += 1 {
			buf[n + 1] = byte(val >> (n * 8))
		}
		buf[0] = transmute(byte)WireTypeMarker{t = t, is_small = false, num = byte(n - 1)}

		resize(&buf, n + 1)
	}

	return io.write_full(w, buf[:])
}

encode_wire_int :: proc(e: ^Encoder, t: WireType, u: u64) -> bool {
	if e.err != nil {
		return false
	}

	c: int
	c, e.err = write_wire_int(e.w, t, u)
	e.n += c

	return e.err == nil
}

encode_uint :: proc(e: ^Encoder, u: u64) -> bool {
	return encode_wire_int(e, .UINT, u)
}

encode_bytes :: proc(e: ^Encoder, b: []byte) -> bool {
	if e.err != nil {
		return false
	}

	encode_wire_int(e, .BYTES, u64(len(b))) or_return

	c: int
	c, e.err = io.write_full(e.w, b)
	e.n += c
	(e.err == nil) or_return

	return true
}

// encode_seq_start
