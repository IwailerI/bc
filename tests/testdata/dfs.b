/* cons[n*100:] contains n_cons[n] connections */
n_cons [100];
cons   [10000];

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

dfs(node, prev) {
    extrn printf;
    printf("%d*n", node+1);

    auto it, n;
    it = 0;
    n = n_cons[node];

    while (it < n) {
        auto v;
        v = cons[node*100 + it];
        if (v != prev) {
            dfs(v, node);
        }        
        it++;
    }
}

main() {
    extrn read_int;
    auto n;
    n = read_int();

    auto it;
    it = n-1;
    while (it--) {
        auto a, b;
        a = read_int(); a--;
        b = read_int(); b--;

        cons[a*100 + n_cons[a]++] = b;
        cons[b*100 + n_cons[b]++] = a;
    }

    it = 0;
    while (it < n) {
        qsort(cons + it * 100, n_cons[it]);
        it++;
    }

    dfs(0, -1);
}
