# Graphs

A flow chart in dot:

```dot
digraph flow {
    rankdir=LR;
    start [shape=oval, label="Start"];
    check [shape=diamond, label="Saved?"];
    done [shape=box, label="Done"];
    start -> check;
    check -> done [label="yes"];
    check -> start [label="no", URL="https://example.com/", href="javascript:alert(1)"];
}
```

An undirected graph, fenced as graphviz, with a colour of its own:

```graphviz
graph pair {
    a [color=red, fontcolor=red];
    a -- b;
}
```

A broken one:

```dot
digraph broken { a -> ; }
```

And ordinary code stays code:

```c
int dot = 1;
```

The paragraph after the graphs still renders.
