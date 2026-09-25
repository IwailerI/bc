package std

import "base:runtime"
import "core:c/libc"
import "core:fmt"
import "core:io"
import "core:os"
import "core:strings"
import "core:sys/linux"
import "core:time"

EOF :: -1

char :: proc "c" (s: cstring, i: i64) -> i64 {
	s := ([^]byte)(s)
	return i64(s[i])
}

chdir :: proc "c" (name: cstring) -> i64 {
	err := linux.chdir(name)

	return -i64(err)
}

chmod :: proc "c" (name: cstring, mode: i64) -> i64 {
	err := linux.chmod(name, transmute(linux.Mode)u32(mode))

	return -i64(err)
}

chown :: proc "c" (name: cstring, owner: i64) -> i64 {
	err := linux.chown(name, linux.Uid(owner), linux.Gid(owner))

	return -i64(err)
}

close :: proc "c" (file: i64) -> i64 {
	err := linux.close(linux.Fd(file))

	return -i64(err)
}

creat :: proc "c" (name: cstring, mode: i64) -> i64 {
	fd, errno := linux.creat(name, transmute(linux.Mode)(u32(mode)))
	if errno != nil {
		return -1
	}

	return i64(fd)
}

ctime :: proc "c" (t: ^[2]i64, dst: ^[8]i64) {
	t := (t[0] & 0xffff) | ((t[1] & 0xffff) << 16)

	res: [(TIME_LEN + 1) / 8]u16le
	ctime64(t, (^[TIME_LEN]byte)(&res))

	for b, idx in res {
		dst[idx] = i64(b)
	}
}

TIME_LEN :: len("Mmm dd hh:mm:ss")

@(rodata)
MONTH := [time.Month][3]byte {
	.January   = "Jan",
	.February  = "Feb",
	.March     = "Mar",
	.April     = "Apr",
	.May       = "May",
	.June      = "Jun",
	.July      = "Jul",
	.August    = "Aug",
	.September = "Sep",
	.October   = "Oct",
	.November  = "Nov",
	.December  = "Dec",
}

ctime64 :: proc "c" (t: i64, dst: ^[TIME_LEN]byte) {
	context = runtime.default_context()

	ts := time.time_add({}, time.Duration(t) * time.Second / 60)

	mon := time.month(ts)
	day := time.day(ts)
	hour, min, sec := time.clock(ts)

	fmt.bprintf(dst[:], "%s %02d %02d:%02d:%02d", MONTH[mon][:], day, hour, min, sec)
}

exec :: proc(program: cstring, args: []cstring) {
	a := make([dynamic]cstring, len(args) + 1)
	copy(a[:], args)

	defer delete(a)

	env, err := os.environ(runtime.default_allocator())
	if err != nil {
		return
	}

	e := make([dynamic]cstring, len(env) + 1)
	defer {
		for v in e {
			delete(v)
		}
		delete(e)
	}

	for kv, idx in env {
		e[idx] = strings.clone_to_cstring(kv)
	}

	linux.execve(program, &a[0], &e[0])
}

execv :: proc "c" (program: cstring, args: [^]cstring, n: i64) {
	context = runtime.default_context()
	exec(program, args[:n])
}

execl :: proc "c" (program: cstring, #c_vararg args: ..cstring) {
	context = runtime.default_context()

	va: libc.va_list
	libc.va_start(&va, args)
	for va_start(&va, args);

	exec(program, args[:])
}

exit :: proc "c" () -> ! {
	linux.exit(0)
}

fork :: proc "c" () -> i64 {
	pid, errno := linux.fork()
	if errno != nil {
		return -i64(errno)
	}
	return i64(pid)
}

Stat :: struct #packed {
	dev:        i64,
	ino:        i64,
	nlink:      i64,
	mode:       i64,
	uid:        i64,
	gid:        i64,
	rdev:       i64,
	size:       i64,
	blksize:    i64,
	blocks:     i64,
	atime_sec:  i64,
	atime_nsec: i64,
	mtime_sec:  i64,
	mtime_nsec: i64,
	ctime_sec:  i64,
	ctime_nsec: i64,
}
#assert(size_of(Stat) == 8 * 16)

fstat_modern :: proc "c" (file: i64, dst: ^Stat) -> i64 {
	res: linux.Stat
	if err := linux.fstat(linux.Fd(file), &res); err != nil {
		return -i64(err)
	}

	dst^ = {
		dev        = i64(res.dev),
		ino        = i64(res.ino),
		nlink      = i64(res.nlink),
		mode       = i64(transmute(u32)res.mode),
		uid        = i64(res.uid),
		gid        = i64(res.gid),
		rdev       = i64(res.rdev),
		size       = i64(res.size),
		blksize    = i64(res.blksize),
		blocks     = i64(res.blocks),
		atime_sec  = i64(res.atime.time_sec),
		atime_nsec = i64(res.atime.time_sec),
		mtime_sec  = i64(res.mtime.time_sec),
		mtime_nsec = i64(res.mtime.time_nsec),
		ctime_sec  = i64(res.ctime.time_sec),
		ctime_nsec = i64(res.ctime.time_nsec),
	}

	return 0
}

getchar :: proc "c" () -> i64 {
	#partial switch b, err := io.read_byte(os.to_reader(os.stdin)); err {
	case .EOF: return EOF
	case nil: return -1
	case: return i64(b)
	}
}

getuid :: proc "c" () -> i64 {
	return i64(linux.getuid())
}
