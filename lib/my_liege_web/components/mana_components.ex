defmodule MyLiegeWeb.ManaComponents do
  @moduledoc """
  The one place where a game colour (`:red`, `:blue`, `:green`, `:yellow`, `:violet`)
  becomes a CSS class, and the components drawn from those colours.

  The colours themselves are the `--color-mana-*` tokens in `assets/css/app.css`. The
  class names are written out in full so Tailwind finds them when scanning the source.
  Imported into every LiveView and component through `MyLiegeWeb.html_helpers/0`.
  """
  use Phoenix.Component

  alias MyLiege.Engine.{Manameter, Pentagon}

  @mana_bg %{
    red: "bg-mana-red",
    blue: "bg-mana-blue",
    green: "bg-mana-green",
    yellow: "bg-mana-yellow",
    violet: "bg-mana-violet"
  }

  @doc """
  The background class for a mana colour; `nil` (no colour) gives faded ink.

      iex> MyLiegeWeb.ManaComponents.mana_bg(:red)
      "bg-mana-red"
  """
  def mana_bg(nil), do: "bg-base-content/30"
  def mana_bg(colour), do: Map.fetch!(@mana_bg, colour)

  @mana_fill %{
    red: "fill-mana-red",
    blue: "fill-mana-blue",
    green: "fill-mana-green",
    yellow: "fill-mana-yellow",
    violet: "fill-mana-violet"
  }

  @mana_stroke %{
    red: "stroke-mana-red",
    blue: "stroke-mana-blue",
    green: "stroke-mana-green",
    yellow: "stroke-mana-yellow",
    violet: "stroke-mana-violet"
  }

  # In viewBox units (the box is 500 wide). At the default size-30 (120px) one pixel is
  # about 4.2 units, so the colour circles are about 47px across, the longest point
  # reaches about 27px from the centre and stops about 2px short of its circle.
  #
  # The drawing is larger than its box and spills over it (the svg has
  # overflow="visible"): the element keeps its size in the layout while the star and
  # circles are drawn bigger. At 120px the circles reach about 17px past the top and
  # about 15px past the sides.
  @meter_center 250
  @meter_circle_radius 98
  @meter_circle_stroke 3
  @meter_outline_stroke 7
  @meter_circle_gap 8
  # Distance from the centre to each circle's centre.
  @meter_ring 223
  # The longest tip, its ink outline included, stops a gap short of its circle's edge.
  @meter_outer_radius @meter_ring - @meter_circle_radius - @meter_circle_stroke / 2 -
                        @meter_outline_stroke / 2 - @meter_circle_gap
  @meter_inner_radius @meter_outer_radius * 96 / 215

  @doc """
  The Manameter as a five-pointed star: one point per colour, in pentagon order
  clockwise from the top, each pointing at a circle of its colour. A point's length
  grows with its colour's share; the star is scaled so the longest point ends a small
  gap short of its circle. An even society (200‰ each) draws a regular star.
  """
  attr :id, :string, required: true
  attr :manameter, Manameter, required: true
  attr :class, :any, default: "size-30"

  def manameter(assigns) do
    %{manameter: manameter} = assigns

    if Manameter.total(manameter) != Manameter.total_shares() do
      raise ArgumentError,
            "manameter shares must sum to #{Manameter.total_shares()}, got: #{inspect(manameter)}"
    end

    colours = Pentagon.colours()
    raw_radii = Enum.map(colours, &(manameter |> Map.fetch!(&1) |> star_radius()))
    longest = Enum.max(raw_radii)
    radii = Enum.map(raw_radii, &(&1 / longest))
    count = length(colours)
    step = 360 / count

    tips =
      radii
      |> Enum.with_index()
      |> Enum.map(fn {radius, i} -> star_point(-90 + i * step, @meter_outer_radius * radius) end)

    # The valley before tip i sits halfway between tips i - 1 and i.
    valleys =
      radii
      |> Enum.with_index()
      |> Enum.map(fn {radius, i} ->
        previous = Enum.at(radii, i - 1)
        star_point(-90 + i * step - step / 2, @meter_inner_radius * (previous + radius) / 2)
      end)

    next_valleys = Enum.drop(valleys, 1) ++ Enum.take(valleys, 1)

    circles = Enum.map(0..(count - 1), &star_point(-90 + &1 * step, @meter_ring))

    segments =
      [colours, valleys, tips, next_valleys, circles]
      |> Enum.zip()
      |> Enum.map(fn {colour, valley, tip, next_valley, circle} ->
        %{
          colour: colour,
          fill: Map.fetch!(@mana_fill, colour),
          stroke: Map.fetch!(@mana_stroke, colour),
          circle: circle,
          points: svg_points([{@meter_center, @meter_center}, valley, tip, next_valley])
        }
      end)

    outline =
      tips
      |> Enum.zip(next_valleys)
      |> Enum.flat_map(&Tuple.to_list/1)
      |> svg_points()

    label =
      colours
      |> Enum.map_join(", ", &"#{&1} #{Map.fetch!(manameter, &1) / 10}%")

    assigns =
      assigns
      |> assign(:segments, segments)
      |> assign(:outline, outline)
      |> assign(:label, "Manameter: " <> label)
      |> assign(:center, @meter_center)
      |> assign(:circle_radius, @meter_circle_radius)
      |> assign(:circle_stroke, @meter_circle_stroke)
      |> assign(:outline_stroke, @meter_outline_stroke)

    ~H"""
    <svg
      id={@id}
      viewBox="0 0 500 500"
      overflow="visible"
      class={@class}
      role="img"
      aria-label={@label}
    >
      <polygon
        :for={segment <- @segments}
        id={"#{@id}-#{segment.colour}"}
        points={segment.points}
        class={[segment.fill, "stroke-ink"]}
        stroke-width="3"
        stroke-linejoin="round"
      />
      <polygon
        points={@outline}
        class="fill-none stroke-ink"
        stroke-width={@outline_stroke}
        stroke-linejoin="round"
      />
      <circle cx={@center} cy={@center} r="5" class="fill-ink" />
      <circle
        :for={%{circle: {x, y}} = segment <- @segments}
        id={"#{@id}-#{segment.colour}-circle"}
        cx={Float.round(x, 2)}
        cy={Float.round(y, 2)}
        r={@circle_radius}
        class={["fill-parchment", segment.stroke]}
        stroke-width={@circle_stroke}
      />
    </svg>
    """
  end

  # Nonlinear: 200‰ (an even share) is the equilibrium, differences around it are
  # amplified and high shares approach the full radius.
  defp star_radius(per_mille) do
    min_radius = 0.15
    max_radius = 1.0
    curve = :math.tanh((per_mille - 200) / 200)

    min_radius + (max_radius - min_radius) * (1 + curve) / 2
  end

  defp star_point(degrees, radius) do
    radians = degrees * :math.pi() / 180

    {@meter_center + radius * :math.cos(radians), @meter_center + radius * :math.sin(radians)}
  end

  defp svg_points(points) do
    Enum.map_join(points, " ", fn {x, y} ->
      "#{Float.round(x / 1, 2)},#{Float.round(y / 1, 2)}"
    end)
  end
end
