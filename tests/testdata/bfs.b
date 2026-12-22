/* cons[n*100:] contains cons_n[n] connections */
cons_n [100];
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

q_node [100];
q_prev [100];
q_depth [100];

main() {
    extrn read_int, printf;

    auto n;
    n = read_int();

    auto it;
    it = n-1;
    while (it--) {
        auto a, b;
        a = read_int(); a--;
        b = read_int(); b--;

        cons[a*100 + cons_n[a]++] = b;
        cons[b*100 + cons_n[b]++] = a;
    }

    it = 0;
    while (it < n) {
        qsort(cons + it * 100, cons_n[it]);
        it++;
    }

    auto q_head, q_tail;
    q_head = q_tail = 0;

    q_node[q_head] = 0;
    q_prev[q_head] = -1;
    q_depth[q_head++] = 1;

    
    while (q_tail < q_head) {
        auto i, node, prev, depth;
        i = q_tail++;
        node = q_node[i];
        prev = q_prev[i];
        depth = q_depth[i];

        printf("%d %d*n", depth, node+1);

        it = 0;
        n = cons_n[node];

        while (it < n) {
            if (cons[node * 100 + it] != prev) {
                q_node[q_head] = cons[node*100 + it];
                q_prev[q_head] = node;
                q_depth[q_head] = depth+1;
                q_head++;
            }
            it++;
        }
    }
}
