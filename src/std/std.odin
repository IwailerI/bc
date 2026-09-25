package std

import "base:runtime"
import "core:fmt"
import "core:io"
import "core:os"
import "core:strings"
import "core:sys/linux"
import "core:time"
import "core:unicode/utf8"

EOF :: -1

char :: proc(s: cstring, i: i64) -> i64 {
	s := ([^]byte)(s)
	return i64(s[i])
}

chdir :: proc(name: cstring) -> i64 {
	err := linux.chdir(path)

	return -i64(err)
}

chmod :: proc(name: cstring, mode: i64) -> i64 {
	err := linux.chmod(name, transmute(linux.Mode)u32(mode))

	return -i64(err)
}

chown :: proc(name: cstring, owner: i64) -> i64 {
	err := linux.chown(name, linux.Uid(owner), linux.Gid(owner))

	return -i64(err)
}

close :: proc(file: i64) -> i64 {
	err := linux.close(linux.Fd(file))

	return -i64(err)
}

creat :: proc(name: cstring, mode: i64) -> i64 {
	fd, errno := linux.creat(name, transmute(linux.Mode)(u32(mode)))
	if errno != nil {
		return -1
	}

	return i64(fd)
}

ctime :: proc(t: ^[2]i64, dst: ^[8]i64) {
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

ctime64 :: proc(t: i64, dst: ^[TIME_LEN]byte) {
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

execv :: proc(program: cstring, args: [^]cstring, n: i64) {
	exec(program, args[:n])
}

// TODO execl with variadic args

exit :: proc() -> ! {
	linux.exit(0)
}

fork :: proc() -> i64 {
	pid, errno := linux.fork()
	if errno != nil {
		return -i64(errno)
	}
	return i64(pid)
}

fstat :: proc() {
	Field :: enum {
		INODE,
		FLAGS,
		LINK_N,
		OWNER_UID,
		SIZE,
		ADDR0,
		ADDR1,
		ADDR2,
		ADDR3,
		ADDR4,
		ADDR5,
		ADDR6,
		ADDR7,
		CTIME_LO,
		CTIME_HI,
		MTIME_LO,
		MTIME_HI,
		UNUSED1,
		UNUSED2,
		UNUSED3,
	}

	State :: [Field]Word
	#assert(size_of(State) == 20 * size_of(Word))

	Word :: i64

	// status[0]   inode number
	// status[1]   flags
	// status[2]   link count
	// status[3]   owner UID
	// status[4]   size
	// status[5]   address 0
	// status[6]   address 1
	// status[7]   address 2
	// status[8]   address 3
	// status[9]   address 4
	// status[10]  address 5
	// status[11]  address 6
	// status[12]  address 7
	// status[13]  creation time, low word
	// status[14]  creation time, high word
	// status[15]  modification time, low word
	// status[16]  modification time, high word
	// status[17]  unused
	// status[18]  unused
	// status[19]  unused

	// status[0]   device number
	// status[1]   i-node number
	// status[2]   protection mode
	// status[3]   link count
	// status[4]   owner user ID
	// status[5]   owner group ID
	// status[6]   file size (high word)
	// status[7]   file size (low word)
	// status[8]   access time (high word)
	// status[9]   access time (low word)
	// status[10]  modification time (high word)
	// status[11]  modification time (low word)
	// status[12]  unused
	// status[13]  unused
	// status[14]  unused
	// status[15]  unused
	// status[16]  unused
	// status[17]  unused
	// status[18]  unused
	// status[19]  unused

	// linux.Stat
	// linux.fstat
}
