#using Pkg
#Pkg.activate("notebook")

module CustomPlutoFunctions
 using PlutoUI , HypertextLiteral, Graphs
    export multi_values , multi_values_table, drawing_board, block_diagram, block_diagram_test,
           block_diagram_inputs
"""
Several functions to create gui elements for pluto notebooks with multiple element including mixed types
"""
 CustomPlutoFunctions

 const DEFAULT_ARGS_DICT = Dict( 
                    
                    NumberField => range(0.0, 1, 1000),
                    CheckBox => false,
                    TextField => 50,
                    Select => ["a" , "b"],
                    MultiSelect => ["a" , "b"],    
                    Slider => range(0.0, 1, 1000),   
                    RangeSlider => range(0.0, 1, 1000)    

                )
const DEFAULT_DEFAULTS_DICT = Dict(

                    NumberField => 1.0,
                    CheckBox => false,
                    TextField => "",
                    Select => "a",
                    MultiSelect => ["a" , "b"],      
                    Slider => 1.0,   
                    RangeSlider => range(0.0, 1, 1000) 

)

struct _OmittedDefault end
const OMITTED_DEFAULT = _OmittedDefault()

"""
    _supported_kwarg_names(T, positional_args...)

Return keyword names declared by constructor methods for `T` that accept the
given number of positional arguments.
"""
function _supported_kwarg_names(T, positional_args...)
    names = Set{Symbol}()
    for method in methods(T)
        positional_arity = method.nargs - 1
        arity_matches = method.isva ?
                        length(positional_args) >= positional_arity :
                        length(positional_args) == positional_arity
        arity_matches || continue
        for name in Base.kwarg_decl(method)
            name == Symbol("...") || push!(names, name)
        end
    end
    return names
end

"""
    same_kwargs_ui_constructor(T, args...; kwargs...)

Construct a PlutoUI widget of type `T`, forwarding only keywords accepted by
its constructor for `args`. Internal omitted-default sentinels are not passed.
"""
function same_kwargs_ui_constructor(T::Type, args...; kwargs...)
    supported_names = _supported_kwarg_names(T, args...)
    if T === CheckBox && length(args) == 1 && haskey(kwargs, :default) &&
            !(kwargs[:default] isa _OmittedDefault)
        args = ()
        supported_names = _supported_kwarg_names(T)
    end
    clean_kwargs = (;
        (name => value for (name, value) in pairs(kwargs)
         if name in supported_names && !(value isa _OmittedDefault))...,
    )
    if T === Slider && haskey(clean_kwargs, :default) &&
            !haskey(clean_kwargs, :max_steps) && !isempty(args) &&
            args[1] isa AbstractVector && length(args[1]) > 1_000 &&
            clean_kwargs.default in args[1]
        clean_kwargs = merge(clean_kwargs, (; max_steps=length(args[1])))
    end
    return T(args...; clean_kwargs...)
end


"""
    _prepare_defaults(widget_types, names, default_values, defaults)

Validate the lengths of widget names and values, then resolve positional
constructor arguments and `default` keyword values from explicit inputs or the
built-in defaults.
"""
function _prepare_defaults(pluto_ui_elements , names , default_values , defaults)

        length(pluto_ui_elements) == length(names) ||
            throw(ArgumentError("Number of gui elements must be the same as the number of names"))
        
        if isnothing(default_values)    
            missing_defaults = filter(element -> !haskey(DEFAULT_ARGS_DICT, element), pluto_ui_elements)
            isempty(missing_defaults) ||
                throw(ArgumentError("Pass `default_values` for widget types without built-in constructor defaults: $(join(string.(missing_defaults), ", "))"))
            default_values =  ntuple( length(names)) do i
               return DEFAULT_ARGS_DICT[pluto_ui_elements[i]]
            end
        else
            length(default_values) == length(names) ||
                throw(ArgumentError("Number of `default_values` must be the same as `names` number"))
        end

        if isnothing(defaults)
            defaults =  ntuple( length(names)) do i
               return get(DEFAULT_DEFAULTS_DICT, pluto_ui_elements[i], OMITTED_DEFAULT)
            end
        else
            length(defaults) == length(names) ||
                throw(ArgumentError("Number of `defaults` must be the same as `names` number"))
        end

        return (default_values , defaults)
    end
"""
    multi_values(  pluto_ui_elements::Union{Tuple , AbstractVector} , names::Union{Tuple , AbstractVector}  ; 
                        title = "no title",
                        default_values=nothing , 
                        defaults = nothing, 
                        common_gui_kwargs... 
                    )

Version for the group of multiple joint gui elements

`default_values` contains the positional constructor argument for each widget;
`defaults` contains its `default` keyword value. Extra keywords are passed only
when declared by that widget's constructor. Widget types without a built-in
positional default require explicit `default_values`.

For `Slider`, if the requested default is present in a vector longer than
PlutoUI's default `max_steps`, the full vector is retained unless `max_steps`
is explicitly supplied.

The widget types, names, `default_values`, and `defaults` are paired by order.
Returns a PlutoUI combined bond whose value is a named tuple keyed by `names`.
"""
function multi_values(  pluto_ui_elements::Union{Tuple , AbstractVector} , 
                        names::Union{Tuple , AbstractVector}  ; 
                        title = "no title",
                        default_values=nothing , 
                        defaults = nothing, 
                        common_gui_kwargs... 
                    ) 

        (_default_values , _defaults) = _prepare_defaults(pluto_ui_elements , names , default_values , defaults)

        PlutoUI.combine() do Child
            @htl("""
            <h6>$title</h6>
            <ul>
            $([
                @htl("<li>$(name): $(Child(name, same_kwargs_ui_constructor(pluto_ui_element , deflt ; default = defdef, common_gui_kwargs...)))</li>")
                for (pluto_ui_element , name , deflt , defdef) in zip(pluto_ui_elements, names, _default_values , _defaults)
            ])
            </ul>
            """)
        end
    end



    """
        multi_values(T::Type, names::Union{Tuple, AbstractVector}; kwargs...)

    Create one widget of type `T` for every name and delegate to the collection
    form of `multi_values`. The same constructor argument, default, and
    supported keyword arguments are applied independently to each widget.
    """
    function multi_values(  T::Type , names::Union{Tuple , AbstractVector}  ; 
                            title = "no title",
                            default_values=nothing , 
                            defaults = nothing, 
                            common_gui_kwargs... 
                        )
                uis= ntuple(Returns(T), length(names))
                multi_values(uis , names ; title = title , default_values = default_values , defaults = defaults, common_gui_kwargs... )
        end

        """
            multi_values(widget_types, names::AbstractDict, unary_operator=identity; kwargs...)

        Create a set of widgets from a dictionary. Dictionary keys become widget
        names, and `unary_operator` is applied to each dictionary value to
        produce that widget's positional constructor argument.
        """
        function multi_values(pluto_elements::Union{ Type , Tuple , AbstractVector} ,
                                names::AbstractDict, 
                                unary_operator = t->t ;
                                title = "no title",
                                defaults = nothing, 
                                common_gui_kwargs... 
                            )
                _names = (keys(names)...,)
                vs = map(unary_operator, (values(names)...,))
                multi_values(pluto_elements , _names ; default_values = vs, defaults = defaults, title = title , common_gui_kwargs...)
        end

   
 
    """
        multi_values_table(widget_types, names; title, column_names, fontsize,
                           default_values, defaults, common_gui_kwargs...)

    Combine multiple PlutoUI widgets into a labeled HTML table. The widget
    types and names must have matching lengths. See `multi_values` for the
    meaning of `default_values`, `defaults`, and keyword filtering.

    `default_values` supplies the constructor argument for each widget;
    `defaults` supplies its `default` keyword. Extra keywords are filtered
    per widget type and ignored when that widget does not support them.
    """
    function multi_values_table(pluto_ui_elements::Union{Tuple , AbstractVector} , 
                                names::Union{Tuple , AbstractVector}  ;  
                                title = "Settings Table",
                                column_names = ("Parameter" , "Value"),
                                fontsize::Int = 14,
                                default_values = nothing, 
                                defaults = nothing, 
                                common_gui_kwargs...)
        
        (_default_values , _defaults) = _prepare_defaults(pluto_ui_elements , names , default_values , defaults)

        PlutoUI.combine() do Child
            @htl("""
            <div class="ui-table-container" style="font-size: $(fontsize)px;">
                <h6 style="margin-bottom: 10px;">$title</h6>
                <table style="width: 100%; border-collapse: collapse;">
                    <thead>
                        <tr style="border-bottom: 2px solid #ddd;">
                            <th style="text-align: left; padding: 8px;">$(column_names[1])</th>
                            <th style="text-align: left; padding: 8px;"> $(column_names[2])</th>
                        </tr>
                    </thead>
                    <tbody>
                    $([
                        @htl("""
                        <tr style="border-bottom: 1px solid #eee;">
                            <td style="padding: 8px; font-weight: 500;">$(name)</td>
                            <td style="padding: 8px;">
                                $(Child(name, same_kwargs_ui_constructor(
                                        pluto_ui_element, 
                                        deflt; 
                                        default = defdef, 
                                        common_gui_kwargs...
                                    )))
                            </td>
                        </tr>
                        """)
                        for (pluto_ui_element, name, deflt, defdef) in zip(pluto_ui_elements, names, _default_values, _defaults)
                    ])
                    </tbody>
                </table>
            </div>
            """)
        end
    end
    """
        multi_values_table(T::Type, names; kwargs...)

    Create a table with one widget of type `T` per name. Widget arguments,
    defaults, and supported common keywords follow the same rules as the
    collection form of `multi_values_table`.
    """
    function multi_values_table(T::Type, names::Union{Tuple, AbstractVector}; 
                                title = "No Title", 
                                column_names = ("Name" , "Value"),
                                fontsize::Int=14,
                                default_values = nothing, 
                                defaults = nothing, 
                                common_gui_kwargs...)

        uis= ntuple(Returns(T), length(names))
        multi_values_table(uis , names ; title = title , 
                    column_names = column_names , fontsize=fontsize ,
                    default_values = default_values , defaults = defaults ,
                    common_gui_kwargs...)
    end
    """
        multi_values_table(widget_types, names::AbstractDict, unary_operator=identity; kwargs...)

    Create a table from a dictionary. Its keys become row labels; its values,
    after applying `unary_operator`, become each widget's positional
    constructor argument.
    """
    function multi_values_table(pluto_elements::Union{ Type , Tuple , AbstractVector} ,
                                names::AbstractDict, 
                                unary_operator = t->t ;
                                title = "no title",
                                column_names = ("Name" , "Value"),
                                fontsize::Int=14,
                                defaults = nothing, 
                                common_gui_kwargs... 
                            )

                _names = (keys(names)...,)
                vs = map(unary_operator, (values(names)...,))
                multi_values_table(pluto_elements , _names ; column_names = column_names , fontsize = fontsize , default_values = vs, defaults = defaults, title = title , common_gui_kwargs...)
    end
    
    """
        drawing_board()

    Create a responsive drawing canvas for Pluto with four pen colors, a
    thickness control, eraser, undo/redo, clear, and PNG/SVG export. Pointer
    events support mouse, touch, and stylus input.

    The bond value is a vector of strokes. Each stroke contains normalized
    `[x, y]` points, color, width, and an eraser flag.
    """
    function drawing_board()
        return @htl("""
            <div class="pluto-drawing-board">
                <style>
                    .pluto-drawing-board .drawing-toolbar {
                        display: flex; flex-wrap: wrap; align-items: center;
                        gap: 8px; margin-bottom: 8px;
                    }
                    .pluto-drawing-board .drawing-toolbar label {
                        display: inline-flex; align-items: center; gap: 5px;
                    }
                    .pluto-drawing-board canvas {
                        display: block; width: 100%; max-width: 800px; height: auto;
                        aspect-ratio: 3 / 2; box-sizing: border-box;
                        border: 1px solid #9ca3af; background: white;
                        cursor: crosshair; touch-action: none;
                    }
                    .pluto-drawing-board .drawing-status {
                        min-height: 1.2em; margin: 4px 0 0; color: #475569;
                    }
                </style>
                <div class="drawing-toolbar">
                    <label>Цвет
                        <select class="drawing-color" aria-label="Цвет пера">
                            <option value="#111827">Чёрный</option>
                            <option value="#e03131">Красный</option>
                            <option value="#1971c2">Синий</option>
                            <option value="#2f9e44">Зелёный</option>
                        </select>
                    </label>
                    <label>Толщина
                        <input class="drawing-width" type="range" min="1" max="24" value="4"
                               aria-label="Толщина пера">
                        <output class="drawing-width-value">4 px</output>
                    </label>
                    <button class="drawing-eraser" type="button" aria-pressed="false">Ластик</button>
                    <button class="drawing-undo" type="button" disabled>Отменить</button>
                    <button class="drawing-redo" type="button" disabled>Повторить</button>
                    <button class="drawing-clear" type="button">Очистить</button>
                    <button class="drawing-png" type="button">Скачать PNG</button>
                    <button class="drawing-svg" type="button">Скачать SVG</button>
                </div>
                <canvas class="drawing-canvas" width="600" height="400"
                        aria-label="Поле для рисования"></canvas>
                <p class="drawing-status" role="status" aria-live="polite"></p>
                <script>
                    const scriptElement = document.currentScript ||
                        (typeof currentScript !== "undefined" ? currentScript : null);
                    if (!scriptElement) throw new Error("Cannot locate the drawing board element");
                    const div = scriptElement.parentElement;
                    const canvas = div.querySelector(".drawing-canvas");
                    const ctx = canvas.getContext("2d");
                    const colorPicker = div.querySelector(".drawing-color");
                    const widthPicker = div.querySelector(".drawing-width");
                    const widthValue = div.querySelector(".drawing-width-value");
                    const eraserButton = div.querySelector(".drawing-eraser");
                    const undoButton = div.querySelector(".drawing-undo");
                    const redoButton = div.querySelector(".drawing-redo");
                    const clearButton = div.querySelector(".drawing-clear");
                    const pngButton = div.querySelector(".drawing-png");
                    const svgButton = div.querySelector(".drawing-svg");
                    const status = div.querySelector(".drawing-status");

                    let strokes = [];
                    let redoStrokes = [];
                    let currentStroke = null;
                    let activePointerId = null;
                    let eraserEnabled = false;
                    let cssWidth = 600;
                    let cssHeight = 400;

                    const clamp = (value) => Math.min(1, Math.max(0, value));
                    const canvasSize = () => ({
                        width: Math.max(1, canvas.clientWidth),
                        height: Math.max(1, canvas.clientHeight)
                    });
                    const pointFor = (event) => {
                        const rect = canvas.getBoundingClientRect();
                        return [
                            clamp((event.clientX - rect.left) / rect.width),
                            clamp((event.clientY - rect.top) / rect.height)
                        ];
                    };
                    const toCanvasPoint = (point) => [
                        point[0] * cssWidth,
                        point[1] * cssHeight
                    ];

                    function drawSegment(stroke, from, to) {
                        const [x1, y1] = toCanvasPoint(from);
                        ctx.save();
                        ctx.globalCompositeOperation = stroke.erase ? "destination-out" : "source-over";
                        ctx.strokeStyle = stroke.color;
                        ctx.fillStyle = stroke.color;
                        ctx.lineWidth = stroke.width;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        if (to === null) {
                            ctx.beginPath();
                            ctx.arc(x1, y1, stroke.width / 2, 0, Math.PI * 2);
                            ctx.fill();
                        } else {
                            const [x2, y2] = toCanvasPoint(to);
                            ctx.beginPath();
                            ctx.moveTo(x1, y1);
                            ctx.lineTo(x2, y2);
                            ctx.stroke();
                        }
                        ctx.restore();
                    }

                    function drawStroke(stroke) {
                        if (stroke.points.length === 1) {
                            drawSegment(stroke, stroke.points[0], null);
                            return;
                        }
                        for (let i = 1; i < stroke.points.length; i++) {
                            drawSegment(stroke, stroke.points[i - 1], stroke.points[i]);
                        }
                    }

                    function redraw() {
                        ctx.clearRect(0, 0, cssWidth, cssHeight);
                        strokes.forEach(drawStroke);
                        if (currentStroke) drawStroke(currentStroke);
                    }

                    function resizeCanvas() {
                        const size = canvasSize();
                        cssWidth = size.width;
                        cssHeight = size.height;
                        const pixelRatio = window.devicePixelRatio || 1;
                        canvas.width = Math.round(cssWidth * pixelRatio);
                        canvas.height = Math.round(cssHeight * pixelRatio);
                        ctx.setTransform(pixelRatio, 0, 0, pixelRatio, 0, 0);
                        redraw();
                    }

                    function updateControls() {
                        undoButton.disabled = strokes.length === 0;
                        redoButton.disabled = redoStrokes.length === 0;
                        eraserButton.setAttribute("aria-pressed", String(eraserEnabled));
                        eraserButton.textContent = eraserEnabled ? "Перо" : "Ластик";
                    }

                    function publishStrokes() {
                        div.value = strokes.map((stroke) => ({
                            points: stroke.points.map((point) => [point[0], point[1]]),
                            color: stroke.color,
                            width: stroke.width,
                            erase: stroke.erase
                        }));
                        div.dispatchEvent(new CustomEvent("input"));
                    }

                    function finishStroke(event) {
                        if (activePointerId === null || event.pointerId !== activePointerId) return;
                        if (event.type === "pointerup" && currentStroke) {
                            const point = pointFor(event);
                            const previous = currentStroke.points[currentStroke.points.length - 1];
                            if (point[0] !== previous[0] || point[1] !== previous[1]) {
                                currentStroke.points.push(point);
                                drawSegment(currentStroke, previous, point);
                            }
                        }
                        activePointerId = null;
                        if (currentStroke) strokes.push(currentStroke);
                        currentStroke = null;
                        redoStrokes = [];
                        publishStrokes();
                        updateControls();
                    }

                    canvas.addEventListener("pointerdown", (event) => {
                        if (event.pointerType === "mouse" && event.button !== 0) return;
                        event.preventDefault();
                        activePointerId = event.pointerId;
                        canvas.setPointerCapture(event.pointerId);
                        currentStroke = {
                            points: [pointFor(event)],
                            color: colorPicker.value,
                            width: Number(widthPicker.value),
                            erase: eraserEnabled
                        };
                        drawSegment(currentStroke, currentStroke.points[0], null);
                    });

                    canvas.addEventListener("pointermove", (event) => {
                        if (event.pointerId !== activePointerId || !currentStroke) return;
                        const point = pointFor(event);
                        const previous = currentStroke.points[currentStroke.points.length - 1];
                        currentStroke.points.push(point);
                        drawSegment(currentStroke, previous, point);
                    });
                    canvas.addEventListener("pointerup", finishStroke);
                    canvas.addEventListener("pointercancel", finishStroke);
                    canvas.addEventListener("lostpointercapture", finishStroke);

                    undoButton.addEventListener("click", () => {
                        if (strokes.length === 0) return;
                        redoStrokes.push(strokes.pop());
                        redraw();
                        publishStrokes();
                        updateControls();
                    });
                    redoButton.addEventListener("click", () => {
                        if (redoStrokes.length === 0) return;
                        strokes.push(redoStrokes.pop());
                        redraw();
                        publishStrokes();
                        updateControls();
                    });
                    eraserButton.addEventListener("click", () => {
                        eraserEnabled = !eraserEnabled;
                        updateControls();
                    });
                    clearButton.addEventListener("click", () => {
                        activePointerId = null;
                        currentStroke = null;
                        strokes = [];
                        redoStrokes = [];
                        redraw();
                        publishStrokes();
                        updateControls();
                        status.textContent = "Холст очищен";
                    });
                    widthPicker.addEventListener("input", () => {
                        widthValue.value = widthPicker.value + " px";
                    });

                    function downloadBlob(blob, filename) {
                        const url = URL.createObjectURL(blob);
                        const link = document.createElement("a");
                        link.href = url;
                        link.download = filename;
                        div.appendChild(link);
                        link.click();
                        link.remove();
                        setTimeout(() => URL.revokeObjectURL(url), 1000);
                    }

                    pngButton.addEventListener("click", () => {
                        const exportCanvas = document.createElement("canvas");
                        exportCanvas.width = canvas.width;
                        exportCanvas.height = canvas.height;
                        const exportContext = exportCanvas.getContext("2d");
                        exportContext.fillStyle = "#ffffff";
                        exportContext.fillRect(0, 0, exportCanvas.width, exportCanvas.height);
                        exportContext.drawImage(canvas, 0, 0);
                        exportCanvas.toBlob((blob) => {
                            if (!blob) {
                                status.textContent = "Не удалось создать PNG";
                                return;
                            }
                            downloadBlob(blob, "pluto-drawing.png");
                            status.textContent = "PNG сохранён";
                        }, "image/png");
                    });

                    svgButton.addEventListener("click", () => {
                        const paths = strokes.map((stroke) => {
                            const color = stroke.erase ? "#ffffff" : stroke.color;
                            const points = stroke.points.map((point) => {
                                return (point[0] * cssWidth) + "," + (point[1] * cssHeight);
                            }).join(" ");
                            if (stroke.points.length === 1) {
                                const point = toCanvasPoint(stroke.points[0]);
                                return '<circle cx="' + point[0] + '" cy="' + point[1] +
                                    '" r="' + (stroke.width / 2) + '" fill="' + color + '"/>';
                            }
                            return '<polyline points="' + points + '" fill="none" stroke="' +
                                color + '" stroke-width="' + stroke.width +
                                '" stroke-linecap="round" stroke-linejoin="round"/>';
                        }).join("");
                        const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="' +
                            cssWidth + '" height="' + cssHeight + '" viewBox="0 0 ' +
                            cssWidth + ' ' + cssHeight + '">' +
                            '<rect width="100%" height="100%" fill="#ffffff"/>' +
                            paths + '</svg>';
                        downloadBlob(new Blob([svg], {type: "image/svg+xml"}), "pluto-drawing.svg");
                        status.textContent = "SVG сохранён";
                    });

                    div.value = [];
                    updateControls();
                    const resizeObserver = new ResizeObserver(resizeCanvas);
                    resizeObserver.observe(canvas);
                    resizeCanvas();
                    if (typeof invalidation !== "undefined") {
                        invalidation.then(() => resizeObserver.disconnect());
                    }
                </script>
            </div>
            """)
    end

    """
        _diagram_edge(edge, nodes)

    Validate an edge specification and normalize it to
    `(source, target, label, route)`, checking that both endpoint coordinates
    refer to occupied cells in `nodes`.
    """
    function _diagram_edge(edge, nodes)
        rows, columns = size(nodes)
        if !(edge isa Tuple && 2 <= length(edge) <= 4)
            throw(ArgumentError("Each edge must be (source, target[, label[, route]])"))
        end

        source, target = edge[1], edge[2]
        label = length(edge) >= 3 ? edge[3] : nothing
        route = length(edge) == 4 ? edge[4] : :direct
        route in (:direct, :left) ||
            throw(ArgumentError("Edge route must be :direct or :left"))
        for point in (source, target)
            if !(point isa Tuple && length(point) == 2 &&
                    all(index -> index isa Integer, point))
                throw(ArgumentError("Edge endpoints must be (row, column) integer tuples"))
            end
            row, column = point
            if !(1 <= row <= rows && 1 <= column <= columns)
                throw(ArgumentError("Edge endpoint $point is outside the block matrix"))
            end
            isnothing(nodes[row, column]) &&
                throw(ArgumentError("Edge endpoint $point refers to an empty block"))
        end
        source == target && throw(ArgumentError("An edge cannot connect a block to itself"))
        route == :left && (source[2] != 1 || target[2] != 1) &&
            throw(ArgumentError("The :left route can only connect blocks in the first column"))
        return (source, target, label, route)
    end

    """
        _diagram_point(row, column, node_width, node_height, gap_x, gap_y, margin)

    Return the SVG center point for the block at the given matrix coordinates.
    """
    function _diagram_point(row, column, node_width, node_height, gap_x, gap_y, margin)
        x = margin + (column - 1) * (node_width + gap_x) + node_width / 2
        y = margin + (row - 1) * (node_height + gap_y) + node_height / 2
        return (x, y)
    end

    """
        _diagram_row_colors(row)

    Return the fill and outline colors assigned to a block row.
    """
    function _diagram_row_colors(row)
        palette = [
            ("#fff5f5", "#e03131"),
            ("#f0f7ff", "#1971c2"),
            ("#f3faf5", "#2f9e44"),
        ]
        row <= length(palette) && return palette[row]

        hue = mod((row - length(palette) - 1) * 137.508 + 45, 360)
        return ("hsl($hue, 85%, 96%)", "hsl($hue, 65%, 42%)")
    end

    """
        _diagram_connection(source, target, node_width, node_height, gap_x,
                            gap_y, margin, arrow_id, route)

    Create an SVG fragment for a directed edge, using either a direct line or
    a left-side routed path.
    """
    function _diagram_connection(source, target, node_width, node_height,
                                  gap_x, gap_y, margin, arrow_id, route)
        source_x, source_y = _diagram_point(source..., node_width, node_height, gap_x, gap_y, margin)
        target_x, target_y = _diagram_point(target..., node_width, node_height, gap_x, gap_y, margin)
        if route == :left
            start_x = margin + (source[2] - 1) * (node_width + gap_x)
            end_x = margin + (target[2] - 1) * (node_width + gap_x)
            route_x = margin / 3
            return @htl("""
                <path d="M $start_x $source_y L $route_x $source_y L $route_x $target_y L $end_x $target_y"
                      fill="none" stroke="#334155" stroke-width="2"
                      marker-end="url(#$arrow_id)"/>
                """)
        end
        dx, dy = target_x - source_x, target_y - source_y
        scale = min((node_width / 2) / abs(dx), (node_height / 2) / abs(dy))
        start_x, start_y = source_x + scale * dx, source_y + scale * dy
        end_x, end_y = target_x - scale * dx, target_y - scale * dy

        return @htl("""
            <line x1="$start_x" y1="$start_y" x2="$end_x" y2="$end_y"
                  stroke="#334155" stroke-width="2" marker-end="url(#$arrow_id)"/>
            """)
    end

    """
        block_diagram(nodes::AbstractMatrix; edges=[])

    Draw a block diagram from a matrix of block labels. Matrix indices are
    `(row, column)` coordinates; each edge is `(source, target)`,
    `(source, target, label)`, or `(source, target, label, route)`, where
    source and target are coordinate tuples and route is `:direct` or `:left`.
    A block label may be a string with newlines or a vector of text lines.

    Example:
    `block_diagram(["A" "B"; "C" "D"]; edges=[((1, 1), (1, 2)), ((1, 2), (2, 2), "result")])`

    A `Graphs.AbstractGraph` can also be passed directly; see
    `block_diagram_inputs` for converting graph vertices and edges.
    """
    function block_diagram(nodes::AbstractMatrix; edges=Tuple[],
                           node_width::Real=180, node_height::Real=90,
                           gap_x::Real=70, gap_y::Real=60, margin::Real=30)
        rows, columns = size(nodes)
        isempty(nodes) && throw(ArgumentError("The block matrix must not be empty"))
        node_width > 0 && node_height > 0 ||
            throw(ArgumentError("Node width and height must be positive"))
        gap_x >= 0 && gap_y >= 0 && margin >= 0 ||
            throw(ArgumentError("Gaps and margin must be non-negative"))

        all(isnothing, nodes) && throw(ArgumentError("The block matrix must contain at least one block"))
        checked_edges = [_diagram_edge(edge, nodes) for edge in edges]
        svg_width = 2margin + columns * node_width + (columns - 1) * gap_x
        svg_height = 2margin + rows * node_height + (rows - 1) * gap_y
        arrow_id = "block-arrow-" * replace(string(gensym(:block_arrow)),
                                             r"[^A-Za-z0-9_-]" => "")

        connections = map(checked_edges) do (source, target, _, route)
            _diagram_connection(source, target, node_width, node_height,
                                gap_x, gap_y, margin, arrow_id, route)
        end
        edge_labels = map(checked_edges) do (source, target, label, route)
            isnothing(label) && return nothing
            source_x, source_y = _diagram_point(source..., node_width, node_height, gap_x, gap_y, margin)
            target_x, target_y = _diagram_point(target..., node_width, node_height, gap_x, gap_y, margin)
            if route == :left
                label_x = margin / 3 + 20
                label_y = (source_y + target_y) / 2
                return @htl("""<text x="$label_x" y="$label_y"
                                     text-anchor="middle" font-size="12" fill="#1e293b"
                                     paint-order="stroke" stroke="white" stroke-width="4"
                                     transform="rotate(-90 $label_x $label_y)">$(label)</text>""")
            end
            @htl("""<text x="$( (source_x + target_x) / 2 )"
                         y="$( (source_y + target_y) / 2 - 7 )"
                         text-anchor="middle" font-size="12" fill="#334155"
                         paint-order="stroke" stroke="white" stroke-width="4">$(label)</text>""")
        end
        occupied_indices = filter(index -> !isnothing(nodes[index]), CartesianIndices(nodes))
        blocks = map(occupied_indices) do index
            row, column = Tuple(index)
            x = margin + (column - 1) * (node_width + gap_x)
            y = margin + (row - 1) * (node_height + gap_y)
            center_x = x + node_width / 2
            fill, stroke = _diagram_row_colors(row)
            lines = nodes[index] isa Union{AbstractVector, Tuple} ?
                    string.(nodes[index]) : split(string(nodes[index]), '\n')
            line_height = 18
            first_y = y + node_height / 2 - (length(lines) - 1) * line_height / 2
            @htl("""
                <g>
                    <rect x="$x" y="$y" width="$node_width" height="$node_height"
                          rx="8" fill="$fill" stroke="$stroke" stroke-width="2"/>
                    $([@htl("""<text x="$center_x" y="$(first_y + (i - 1) * line_height)"
                                  text-anchor="middle" font-size="14" fill="#1e293b">$(line)</text>""")
                       for (i, line) in enumerate(lines)])
                </g>
                """)
        end

        return @htl("""
            <svg viewBox="0 0 $svg_width $svg_height" width="100%"
                 style="max-width: $(svg_width)px; background: #ffffff; border: 1px solid #d0d7de; border-radius: 10px; font-family: system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif;">
                <defs>
                    <marker id="$arrow_id" viewBox="0 0 10 10" refX="8" refY="5"
                            markerWidth="7" markerHeight="7" orient="auto">
                        <path d="M 0 1 L 10 5 L 0 9 z" fill="#334155"/>
                    </marker>
                </defs>
                $connections
                $edge_labels
                $blocks
            </svg>
            """)
    end

    """
        block_diagram_inputs(graph::Graphs.AbstractGraph; labels=nothing, ncols=nothing, positions=nothing)

    Convert a directed Graphs.jl graph into the `nodes` matrix and `edges`
    accepted by `block_diagram`. By default vertices are placed in row-major
    order in a near-square grid. `positions` may be a dictionary mapping each
    vertex to a `(row, column)` coordinate instead.

    Example:
    ```julia
    using Graphs
    graph = DiGraph(4)
    add_edge!(graph, 1, 2)
    add_edge!(graph, 1, 3)
    block_diagram(graph; labels=["Input", "A", "B", "Output"], ncols=2)
    ```
    """
    function block_diagram_inputs(graph::Graphs.AbstractGraph;
                                  labels=nothing,
                                  ncols::Union{Nothing, Integer}=nothing,
                                  positions::Union{Nothing, AbstractDict}=nothing)
        Graphs.is_directed(graph) ||
            throw(ArgumentError("block_diagram requires a directed Graphs.jl graph; use Graphs.DiGraph"))

        vertices = collect(Graphs.vertices(graph))
        isempty(vertices) && throw(ArgumentError("The graph must contain at least one vertex"))
        label_values = isnothing(labels) ? string.(vertices) : collect(labels)
        length(label_values) == length(vertices) ||
            throw(ArgumentError("The number of labels must match the number of graph vertices"))

        vertex_positions = Dict{Int, Tuple{Int, Int}}()
        if isnothing(positions)
            columns = isnothing(ncols) ? ceil(Int, sqrt(length(vertices))) : ncols
            columns > 0 || throw(ArgumentError("ncols must be positive"))
            for (index, vertex) in enumerate(vertices)
                vertex_positions[vertex] = (cld(index, columns), mod1(index, columns))
            end
        else
            isnothing(ncols) ||
                throw(ArgumentError("Specify either positions or ncols, not both"))
            length(positions) == length(vertices) ||
                throw(ArgumentError("positions must contain exactly one coordinate for each graph vertex"))
            for vertex in vertices
                haskey(positions, vertex) ||
                    throw(ArgumentError("positions is missing graph vertex $vertex"))
                point = positions[vertex]
                if !(point isa Tuple && length(point) == 2 &&
                        all(index -> index isa Integer && index > 0, point))
                    throw(ArgumentError("Each vertex position must be a positive (row, column) integer tuple"))
                end
                vertex_positions[vertex] = (Int(point[1]), Int(point[2]))
            end
            length(unique(values(vertex_positions))) == length(vertices) ||
                throw(ArgumentError("Each graph vertex must have a unique grid position"))
        end

        rows = maximum(first, values(vertex_positions))
        columns = maximum(last, values(vertex_positions))
        nodes = Matrix{Any}(undef, rows, columns)
        fill!(nodes, nothing)
        for (vertex, label) in zip(vertices, label_values)
            nodes[vertex_positions[vertex]...] = label
        end

        edges = Tuple[]
        for edge in Graphs.edges(graph)
            source, target = Graphs.src(edge), Graphs.dst(edge)
            source == target &&
                throw(ArgumentError("Self-loops are not supported in block diagrams"))
            push!(edges, (vertex_positions[source], vertex_positions[target]))
        end

        return (; nodes, edges, positions=vertex_positions)
    end

    """
        block_diagram(graph::Graphs.AbstractGraph; labels=nothing, ncols=nothing, positions=nothing, kwargs...)

    Render a directed Graphs.jl graph as a block diagram. Vertices are placed
    in a near-square grid by default; `labels`, `ncols`, and `positions` are
    forwarded to `block_diagram_inputs`, while remaining keywords configure
    the SVG renderer.
    """
    function block_diagram(graph::Graphs.AbstractGraph;
                           labels=nothing, ncols=nothing, positions=nothing, kwargs...)
        inputs = block_diagram_inputs(graph; labels, ncols, positions)
        return block_diagram(inputs.nodes; edges=inputs.edges, kwargs...)
    end

    """
        block_diagram_test()

    Example call of the generic renderer using the blocks and main connections
    from the original thermal-control diagram.
    """
    function block_diagram_test()
        nodes = Matrix{Vector{String}}(undef, 3, 2)
        nodes[1, 1] = [
            "Нагреваемый образец + лампы",
            "Истинное поле T(x, t) в слое",
            "Нагрев через верхнюю границу",
        ]
        nodes[1, 2] = [
            "Термопары (верх и низ)",
            "Измерения yₖ = [T_верх, T_низ]ᵀ",
            "Шум и дрейф bₖ верхней ТП",
        ]
        nodes[2, 1] = [
            "Шаг 1. Прогноз (прямая задача)",
            "Решатель Кранка — Николсона",
            "Расчёт якобиана Fₖ = ∂a_d / ∂x",
            "Априорный профиль T̂_{k|k-1}",
            "Ковариация ошибки P_{k|k-1}",
        ]
        nodes[2, 2] = [
            "Шаг 2. Коррекция (слияние данных)",
            "Невязка eₖ = yₖ − C·x̂_{k|k-1}",
            "Взвешивание по Rₖ⁻¹ и P⁻¹",
            "Скорректированный профиль T̂_{k|k}",
            "Оценка смещения верхней ТП b̂ₖ",
        ]
        nodes[3, 1] = [
            "Фиксатор нулевого порядка (ZOH)",
            "Берём только первый шаг u*ₖ",
            "Постоянный сигнал на [tₖ, tₖ₊₁)",
            "Управляющий сигнал на тиристоры",
        ]
        nodes[3, 2] = [
            "Шаг 3. Оптимизация на горизонте H",
            "Минимизация J с весами Q_mpc, r_mpc",
            "Ограничения на u и изменение температуры",
            "Оптимальная последовательность",
            "напряжений u*ₖ, ..., u*ₖ₊ₕ₋₁",
        ]

        edges = [
            ((1, 1), (1, 2), "Тепловой отклик"),
            ((2, 1), (2, 2), "Прогноз"),
            ((3, 2), (3, 1), "Оптимальное управление"),
            ((1, 2), (2, 2), "Сырые данные yₖ"),
            ((2, 2), (3, 2), "Нач. условие x̂_{k|k}"),
            ((3, 1), (2, 1), "Прошлое управление"),
            ((2, 2), (2, 1), "Обратная связь"),
            ((3, 1), (1, 1), "Напряжение u*ₖ", :left),
        ]
        return block_diagram(nodes; edges, node_width=340, node_height=150,
                             gap_x=70, gap_y=40, margin=55)
    end

    #=function block_diagram() 
        html"""
                <svg viewBox="0 0 860 640" width="100%" style="max-width: 860px; background: #ffffff; border: 1px solid #d0d7de; border-radius: 10px; font-family: system-ui, -apple-system, 'Segoe UI', Roboto, sans-serif;">
                <defs>
                    <marker id="arrow" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
                    <path d="M 0 1 L 10 5 L 0 9 z" fill="#334155"/>
                    </marker>
                    <marker id="arrow-dash" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
                    <path d="M 0 1 L 10 5 L 0 9 z" fill="#64748b"/>
                    </marker>
                </defs>

                <!-- Контур 1: Железо -->
                <rect x="30" y="20" width="800" height="145" rx="10" fill="#fff5f5" stroke="#e03131" stroke-width="1.5" stroke-dasharray="6,4"/>
                <text x="48" y="44" font-size="14" font-weight="700" fill="#c92a2a">1. Железо (Установка лампового нагрева, задача II)</text>

                <rect x="55" y="60" width="320" height="86" rx="8" fill="#ffe3e3" stroke="#e03131" stroke-width="2"/>
                <text x="215" y="88" text-anchor="middle" font-size="14" font-weight="700" fill="#1e293b">Нагреваемый образец + лампы</text>
                <text x="215" y="110" text-anchor="middle" font-size="12.5" fill="#334155">Истинное поле T(x, t) в слое</text>
                <text x="215" y="130" text-anchor="middle" font-size="12" fill="#475569">Нагрев через верхнюю границу</text>

                <rect x="485" y="60" width="320" height="86" rx="8" fill="#ffe3e3" stroke="#e03131" stroke-width="2"/>
                <text x="645" y="88" text-anchor="middle" font-size="14" font-weight="700" fill="#1e293b">Термопары (верх и низ)</text>
                <text x="645" y="110" text-anchor="middle" font-size="12.5" fill="#334155">Измерения yₖ = [T_верх, T_низ]ᵀ</text>
                <text x="645" y="130" text-anchor="middle" font-size="12" fill="#475569">Верхняя ТП с шумом и дрейфом bₖ (для учета возможной деградации цемента)</text>

                <!-- Стрелка внутри железа -->
                <line x1="375" y1="103" x2="480" y2="103" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>
                <text x="430" y="94" text-anchor="middle" font-size="11.5" fill="#334155">Тепловой отклик</text>

                <!-- Контур 2: Наблюдатель EKF -->
                <rect x="30" y="195" width="800" height="195" rx="10" fill="#f0f7ff" stroke="#1971c2" stroke-width="1.5" stroke-dasharray="6,4"/>
                <text x="48" y="219" font-size="14" font-weight="700" fill="#1864ab">2. Наблюдатель состояния (Расширенный фильтр Калмана — EKF)</text>

                <rect x="55" y="236" width="340" height="134" rx="8" fill="#d0ebff" stroke="#1971c2" stroke-width="2"/>
                <text x="225" y="262" text-anchor="middle" font-size="14" font-weight="700" fill="#1e293b">Шаг 1. Прогноз (Прямая 1D-задача)</text>
                <text x="225" y="285" text-anchor="middle" font-size="12.5" fill="#334155">Решатель Кранка — Николсона a_d(x̂, u)</text>
                <text x="225" y="306" text-anchor="middle" font-size="12.5" fill="#334155">+ расчёт якобиана Fₖ = ∂a_d / ∂x</text>
                <text x="225" y="330" text-anchor="middle" font-size="12" font-weight="600" fill="#1864ab">→ Априорный профиль T̂_{k|k-1}</text>
                <text x="225" y="350" text-anchor="middle" font-size="12" font-weight="600" fill="#1864ab">и ковариация ошибки P_{k|k-1}</text>

                <rect x="465" y="236" width="340" height="134" rx="8" fill="#d0ebff" stroke="#1971c2" stroke-width="2"/>
                <text x="635" y="262" text-anchor="middle" font-size="14" font-weight="700" fill="#1e293b">Шаг 2. Коррекция (Слияние данных)</text>
                <text x="635" y="285" text-anchor="middle" font-size="12.5" fill="#334155">Невязка eₖ = yₖ − C·x̂_{k|k-1}</text>
                <text x="635" y="306" text-anchor="middle" font-size="12.5" fill="#334155">Взвешивание по Rₖ⁻¹ (доверие ТП) и P⁻¹</text>
                <text x="635" y="330" text-anchor="middle" font-size="12" font-weight="600" fill="#1864ab">→ Скорректированный профиль T̂_{k|k}</text>
                <text x="635" y="350" text-anchor="middle" font-size="12" font-weight="600" fill="#1864ab">и оценка смещения верхней ТП b̂ₖ</text>

                <!-- Стрелка внутри EKF -->
                <line x1="395" y1="303" x2="460" y2="303" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>
                <text x="430" y="294" text-anchor="middle" font-size="11.5" fill="#334155">Прогноз</text>

                <!-- Контур 3: MPC -->
                <rect x="30" y="420" width="800" height="195" rx="10" fill="#f3faf5" stroke="#2f9e44" stroke-width="1.5" stroke-dasharray="6,4"/>
                <text x="48" y="444" font-size="14" font-weight="700" fill="#2b8a3e">3. Оптимальное управление (MPC — Обратная граничная задача)</text>

                <rect x="465" y="460" width="340" height="134" rx="8" fill="#d3f9d8" stroke="#2f9e44" stroke-width="2"/>
                <text x="635" y="486" text-anchor="middle" font-size="14" font-weight="700" fill="#1e293b">Шаг 3. Оптимизация на горизонте H</text>
                <text x="635" y="509" text-anchor="middle" font-size="12.5" fill="#334155">Минимизация J с весами Q_mpc, r_mpc</text>
                <text x="635" y="530" text-anchor="middle" font-size="12.5" fill="#334155">Учёт ограничений: 0 ≤ u ≤ u_max, |ΔT| ≤ ΔT_max</text>
                <text x="635" y="554" text-anchor="middle" font-size="12" font-weight="600" fill="#2b8a3e">→ Оптимальная последовательность</text>
                <text x="635" y="574" text-anchor="middle" font-size="12" font-weight="600" fill="#2b8a3e">напряжений u*ₖ, u*_{k+1}, ..., u*_{k+H-1}</text>

                <rect x="55" y="460" width="340" height="134" rx="8" fill="#d3f9d8" stroke="#2f9e44" stroke-width="2"/>
                <text x="225" y="486" text-anchor="middle" font-size="14" font-weight="700" fill="#1e293b">Фиксатор нулевого порядка (ZOH)</text>
                <text x="225" y="509" text-anchor="middle" font-size="12.5" fill="#334155">Берём только первый шаг u*ₖ</text>
                <text x="225" y="530" text-anchor="middle" font-size="12.5" fill="#334155">Держим постоянным на такте [tₖ, t_{k+1})</text>
                <text x="225" y="556" text-anchor="middle" font-size="12" font-weight="600" fill="#2b8a3e">→ Управляющий сигнал на тиристоры</text>
                <text x="225" y="576" text-anchor="middle" font-size="12" font-weight="600" fill="#2b8a3e">и в модель прогноза на след. такт</text>

                <!-- Стрелка внутри MPC -->
                <line x1="465" y1="527" x2="400" y2="527" stroke="#334155" stroke-width="2" marker-end="url(#arrow)"/>
                <text x="430" y="518" text-anchor="middle" font-size="11.5" fill="#334155">u*ₖ ... u*_{k+H-1}</text>

                <!-- Внешние связи между блоками -->
                <!-- Термопары -> Коррекция -->
                <line x1="645" y1="146" x2="645" y2="231" stroke="#334155" stroke-width="2.2" marker-end="url(#arrow)"/>
                <rect x="653" y="170" width="128" height="22" rx="4" fill="#ffffff" opacity="0.9"/>
                <text x="657" y="185" font-size="12" font-weight="600" fill="#1e293b">Сырые данные yₖ</text>

                <!-- Коррекция -> MPC -->
                <line x1="645" y1="370" x2="645" y2="455" stroke="#334155" stroke-width="2.2" marker-end="url(#arrow)"/>
                <rect x="653" y="394" width="155" height="22" rx="4" fill="#ffffff" opacity="0.9"/>
                <text x="657" y="409" font-size="12" font-weight="600" fill="#1e293b">Нач. условие x̂_{k|k}</text>

                <!-- ZOH -> Образец (слева вверх) -->
                <path d="M 55 527 L 16 527 L 16 103 L 50 103" fill="none" stroke="#334155" stroke-width="2.2" marker-end="url(#arrow)"/>
                <rect x="22" y="295" width="24" height="110" rx="4" fill="#ffffff" opacity="0.9"/>
                <text x="38" y="350" text-anchor="middle" font-size="12" font-weight="600" fill="#1e293b" transform="rotate(-90 38 350)">Напряжение u*ₖ</text>

                <!-- ZOH -> Прогноз (пунктир) -->
                <line x1="225" y1="460" x2="225" y2="375" stroke="#64748b" stroke-width="1.8" stroke-dasharray="5,4" marker-end="url(#arrow-dash)"/>
                <rect x="232" y="394" width="152" height="22" rx="4" fill="#ffffff" opacity="0.9"/>
                <text x="236" y="409" font-size="11.5" fill="#475569">Прошлое упр. u_{k-1}</text>

                <!-- Коррекция -> Прогноз (обратная связь на след. такт, пунктир) -->
                <path d="M 465 345 L 400 345" fill="none" stroke="#64748b" stroke-width="1.8" stroke-dasharray="5,4" marker-end="url(#arrow-dash)"/>
                <text x="432" y="362" text-anchor="middle" font-size="11" fill="#475569">x̂_{k-1|k-1}</text>
                </svg>
                """
    end=#
end