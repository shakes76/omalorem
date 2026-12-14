# Diagrams

A flow chart with subgraphs, quoted labels and edge labels:

```mermaid
flowchart LR
    subgraph Notes["Reading Notes (This Folder)"]
        N1["Ch. 1: Vectors\nand Spaces"]
        N2["Ch. 2: Operators,\nKernels and Waves"]
        N1 --> N2
    end

    subgraph Talks["Talks 1-2"]
        T1["Talk 1: Overview"]
        T2["Talk 2: Details"]
    end

    N1 --> T1
    N2 -->|"Builds on\n(Ch. 2)"| T2
    N1 -.-> T2
    START{Saved?} -->|yes| T1
    click N1 "javascript:alert(1)"
```

A sequence diagram:

```mermaid
sequenceDiagram
    Editor->>Preview: markdown
    Preview-->>Editor: rendered
```

A broken one:

```mermaid
flowchart LR
    A -->
```

The paragraph after the diagrams still renders.
