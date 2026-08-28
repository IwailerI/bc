main() {}
printn(n, b) {
    extrn putchar;
    auto a;
    if (a=(n/b)) printn(a, b);
    putchar(((n%b) + '0'));
}


/*
IR:

external $3 = "putchar"

func $1(): ; main
@4:
	ret

func $2(%5, %6): ; printnt(n, b)
	stack %5[1] ; arg n
	stack %6[1] ; arg b
	stack %7[1] ; local a
@14:
	%8 = COPY %7 ; %8 = address of a
	%9 = LOAD %5 ; %9 = value of n
	%10 = LOAD %6 ; %10 = value of b
	%11 = %9 DIV %10 ; %11 = n / b
	%8 STORE %11 ; a = n / b

    ; if %11 != 0
	cond %11 nz=@12 z=@13
@12:
@19:
	%15 = LOAD $2 ; %15 = func printn
	%16 = LOAD %7 ; %16 = value of a
	%17 = LOAD %6 ; %17 = value of b
	%18 = CALL %15(%16, %17) ; %18 = printn(a, b)
@13:
    ; end if

@27:
	%20 = LOAD $3 ; %20 = extern putchar
	%21 = LOAD %5 ; %21 = value of n
	%22 = LOAD %6 ; %22 = value of b
	%23 = %21 MOD %22 ; %23 = n % b
	%24 = COPY 48 ; %24 = '0'
	%25 = %23 ADD %24 ; %25 = (n%b) + '0'
	%26 = CALL %20(%25) ; %26 = putchar((n%b) + '0')
	ret
*/
