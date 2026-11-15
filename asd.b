main() {
    myprintn(1234, 2);
}

myprintn(n, b) {
    extrn putchar;
    auto a;
    if (a=(n/b)) myprintn(a, b);
    putchar(((n%b) + '0'));
}

