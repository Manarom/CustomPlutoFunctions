using CustomPlutoFunctions
using PlutoUI
using Test

@testset "PlutoUI control defaults and keyword filtering" begin
    names = (:t1, :t2, :t3, :t4, :t5, :t6)
    ranges = ntuple(_ -> range(0, 200, 2001), 6)
    defaults = (20.0, 40.0, 90.0, 90.0, 120.0, 120.0)

    table = multi_values_table(
        Slider,
        names;
        default_values=ranges,
        defaults=defaults,
        show_value=true,
    )
    sliders = getfield(table, :captured_bonds)
    @test getfield.(sliders, :default) == collect(defaults)
    @test all(slider.show_value for slider in sliders)

    widget_types = (Slider, CheckBox, TextField, Select, MultiSelect)
    arguments = (0:10, false, 30, ["red", "blue"], ["a", "b"])
    widget_defaults = (4, true, "hello", "blue", ["b"])
    mixed = multi_values_table(
        widget_types,
        (:slider, :checkbox, :text, :select, :multi);
        default_values=arguments,
        defaults=widget_defaults,
        show_value=true,
        placeholder="type here",
        size=4,
    )
    widgets = getfield(mixed, :captured_bonds)
    @test widgets[1].default == 4 && widgets[1].show_value
    @test widgets[2].default
    @test widgets[3].default == "hello" && widgets[3].placeholder == "type here"
    @test widgets[4].default == "blue"
    @test widgets[5].default == ["b"] && widgets[5].size == 4
end

@testset "Generic and single-widget constructors" begin
    single = multi_values((Slider,), (:value,);
                          default_values=(0:10,), defaults=(4,), show_value=true)
    @test getfield.(getfield(single, :captured_bonds), :default) == [4]

    button = multi_values_table(Button, (:run,);
                                default_values=("Run",), show_value=true)
    @test length(getfield(button, :captured_bonds)) == 1

    @test_throws ArgumentError multi_values_table(Button, (:run,))
end

@testset "Drawing board controls" begin
    html = sprint(show, MIME"text/html"(), drawing_board())
    @test count("<option", html) == 4
    @test all(occursin(control, html) for control in (
        "drawing-eraser", "drawing-undo", "drawing-redo",
        "drawing-clear", "drawing-png", "drawing-svg",
        "pointerdown", "ResizeObserver",
    ))
end
