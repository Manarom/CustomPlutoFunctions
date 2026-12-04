# CustomPlutoFunctions.jl

Utilities for building Pluto notebook controls, block diagrams, and an
interactive drawing board with PlutoUI.

## Features

- Combine multiple PlutoUI widgets into a named control group or HTML table.
- Set each widget's constructor arguments and initial `default` value.
- Pass common keyword arguments to mixed widget types; keywords not supported
  by a widget's constructor are ignored for that widget.
- Render block diagrams from a matrix of labels or from a directed Graphs.jl
  graph.
- Use an interactive drawing board with four colors, adjustable pen width,
  erasing, undo/redo, and PNG/SVG export.

## Installation

Clone or download this repository, then instantiate its Julia environment:

```julia
using Pkg
Pkg.activate(".")
Pkg.instantiate()
```

In another Julia project, add this package by its local path:

```julia
using Pkg
Pkg.develop(path="/path/to/CustomPlutoFunctions")
```

## PlutoUI controls

Use the functions in a Pluto notebook. The `default_values` tuple contains one
positional constructor argument per widget. The `defaults` tuple contains the
initial value passed using the widget's `default` keyword. Both tuples follow
the order of the names.

```julia
using PlutoUI
using CustomPlutoFunctions

ranges = ntuple(_ -> range(0, 200, length=2001), 6)
initial_values = (20.0, 40.0, 90.0, 90.0, 120.0, 120.0)

@bind trajectory_regime multi_values_table(
    Slider,
    (:t1, :t2, :t3, :t4, :t5, :t6);
    default_values=ranges,
    defaults=initial_values,
    show_value=true,
)
```

<p align="center">
  <img src="docs/images/pluto-controls-table.png" alt="Six sliders shown in a table" width="85%">
</p>

`trajectory_regime` is a named tuple keyed by `:t1` through `:t6`.

The same controls can be shown as a list instead of a table:

```julia
@bind settings multi_values(
    Slider,
    (:start, :stop);
    default_values=(0:100, 0:100),
    defaults=(10, 80),
    show_value=true,
)
```

<p align="center">
  <img src="docs/images/pluto-controls-list.png" alt="Start and stop sliders shown as a list" width="70%">
</p>

Widget types can be mixed. Shared keywords are passed only to constructors
that declare them:

```julia
@bind controls multi_values_table(
    (Slider, CheckBox, TextField),
    (:level, :enabled, :comment);
    default_values=(0:10, false, 30),
    defaults=(4, true, "Seminar notes"),
    show_value=true,
    placeholder="Type here",
)
```

<p align="center">
  <img src="docs/images/pluto-controls-mixed.png" alt="Mixed slider, checkbox, and text field controls" width="85%">
</p>

The slider's `max_steps` can be provided explicitly. If a slider has more than
1,000 values and its requested default is present in that vector, the full
vector is retained by default so the initial value is not rounded to a nearby
step.

## Block diagrams

### Matrix input

Rows and columns in the matrix define the block layout. Edges connect
`(row, column)` coordinates and may include a label. The optional `:left` route
draws a feedback edge around the left side of the first column.

```julia
nodes = [
    "Input"   "Model"
    "Sensor"  "Output"
]

edges = [
    ((1, 1), (1, 2), "signal"),
    ((1, 2), (2, 2), "estimate"),
    ((2, 2), (2, 1), "feedback"),
    ((2, 1), (1, 1), "control", :left),
]

block_diagram(nodes; edges)
```

<p align="center">
  <img src="docs/images/matrix-diagram.png" alt="Block diagram rendered from a matrix" width="70%">
</p>

### Graphs.jl input

Pass a directed graph directly, or convert it to the matrix and edge arguments
with `block_diagram_inputs`:

```julia
using Graphs

graph = DiGraph(4)
add_edge!(graph, 1, 2)
add_edge!(graph, 1, 3)
add_edge!(graph, 2, 4)
add_edge!(graph, 3, 4)

block_diagram(
    graph;
    labels=["Input", "Step A", "Step B", "Output"],
    ncols=2,
)
```

<p align="center">
  <img src="docs/images/graph-diagram.png" alt="Block diagram rendered from a directed graph" width="70%">
</p>

By default, vertices are placed in a near-square grid in vertex order. Set
`ncols` to choose the number of columns, or pass `positions`, a dictionary
mapping every vertex to a `(row, column)` tuple. Graph diagrams require a
directed graph and currently do not support self-loops.

## Drawing board

```julia
@bind strokes drawing_board()
```

<p align="center">
  <img src="docs/images/drawing-board.png" alt="Drawing board with red and blue pen strokes" width="80%">
</p>

The board supports mouse, touch, and stylus input. It offers black, red, blue,
and green pens; adjustable width; an eraser; undo/redo; clear; and PNG/SVG
downloads. The bond value is a vector of stroke records containing normalized
`[x, y]` points, color, width, and an eraser flag.

## Tests

Run the package tests with:

```julia
using Pkg
Pkg.test()
```

## License

This project is distributed under the [MIT License](./LICENSE).
