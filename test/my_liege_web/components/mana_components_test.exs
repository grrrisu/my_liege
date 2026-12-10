defmodule MyLiegeWeb.ManaComponentsTest do
  use ExUnit.Case, async: true

  alias MyLiege.Engine.Pentagon
  alias MyLiegeWeb.ManaComponents

  doctest ManaComponents

  test "every game colour has a mana class" do
    for colour <- Pentagon.colours() do
      assert ManaComponents.mana_bg(colour) == "bg-mana-#{colour}"
    end
  end

  test "no colour is neutral" do
    assert ManaComponents.mana_bg(nil) == "bg-base-content/30"
  end

  describe "manameter/1" do
    import Phoenix.LiveViewTest

    alias MyLiege.Engine.Manameter

    @even %Manameter{red: 200, blue: 200, green: 200, yellow: 200, violet: 200}

    test "draws one coloured point per colour, each ending in a circle of its colour" do
      document = render_meter(@even)

      for colour <- Pentagon.colours() do
        assert document |> LazyHTML.query("#meter-#{colour}") |> LazyHTML.attribute("class") ==
                 ["fill-mana-#{colour} stroke-ink"]

        assert document
               |> LazyHTML.query("#meter-#{colour}-circle")
               |> LazyHTML.attribute("class") ==
                 ["fill-parchment stroke-mana-#{colour}"]
      end
    end

    test "a larger share draws a longer point" do
      document = render_meter(%{@even | red: 400, blue: 0})

      assert tip_distance(document, :red) > tip_distance(document, :green)
      assert tip_distance(document, :green) > tip_distance(document, :blue)
    end

    test "the longest point ends closest to its circle" do
      document = render_meter(%{@even | red: 400, blue: 0})
      longest = tip_distance(document, :red)

      for colour <- Pentagon.colours() do
        # Every circle sits on the same ring, beyond the longest tip.
        assert_in_delta circle_distance(document, colour), circle_distance(document, :red), 0.05
        assert circle_distance(document, colour) > longest
        if colour != :red, do: assert(tip_distance(document, colour) < longest)
      end
    end

    test "an even society draws equal points" do
      document = render_meter(@even)
      distances = Enum.map(Pentagon.colours(), &tip_distance(document, &1))

      assert Enum.max(distances) - Enum.min(distances) < 0.05
    end

    test "shares that do not sum to 1000 are rejected" do
      assert_raise ArgumentError, fn -> render_meter(%{@even | red: 0}) end
    end

    defp render_meter(manameter) do
      (&ManaComponents.manameter/1)
      |> render_component(id: "meter", manameter: manameter)
      |> LazyHTML.from_fragment()
    end

    # Distance of a point's tip (the third polygon point) from the centre (250, 250).
    defp tip_distance(document, colour) do
      [points] = document |> LazyHTML.query("#meter-#{colour}") |> LazyHTML.attribute("points")

      [x, y] =
        points
        |> String.split(" ")
        |> Enum.at(2)
        |> String.split(",")
        |> Enum.map(&String.to_float/1)

      distance_from_centre(x, y)
    end

    defp circle_distance(document, colour) do
      circle = LazyHTML.query(document, "#meter-#{colour}-circle")
      [x] = circle |> LazyHTML.attribute("cx") |> Enum.map(&String.to_float/1)
      [y] = circle |> LazyHTML.attribute("cy") |> Enum.map(&String.to_float/1)

      distance_from_centre(x, y)
    end

    defp distance_from_centre(x, y), do: :math.sqrt((x - 250) ** 2 + (y - 250) ** 2)
  end
end
