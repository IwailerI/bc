qsort(data, size) {
    auto t;

    if (size == 2) {
        if (data[0] > data[1]) {
            t = data[0];
            data[0] = data[1];
            data[1] = t;
        }
    }
    if (size <= 2) { return; }

    auto i, j, pivot;

    pivot = data[size-1];

    i = 0; /* pivot index */
    j = 0;
    while (j < size-1) {
        if (data[j] <= pivot) {
            t = data[j];
            data[j] = data[i];
            data[i] = t;
            i++;
        }
        j++;
    }

    t = data[size-1];
    data[size-1] = data[i];
    data[i] = t;

    qsort(data, i);
    qsort(data+i+1, size-i-1);
}

data [1000];

main() {
    extrn read_int, printf;

    auto n;
    n = read_int();

    auto it;
    it = 0;
    while (it < n) {
        data[it] = read_int();
        it++;
    }

    qsort(data, n);

    it = 0;
    while (it < n) {
        printf(" %d", data[it]);
        it++;
    }

    printf("*n");
}
