defmodule MyLiegeWeb.ManaComponents do
  @moduledoc """
  The one place where a game colour (`:red`, `:blue`, `:green`, `:yellow`, `:violet`)
  becomes a CSS class.

  The colours themselves are the `--color-mana-*` tokens in `assets/css/app.css`. The
  class names are written out in full so Tailwind finds them when scanning the source.
  Imported into every LiveView and component through `MyLiegeWeb.html_helpers/0`.
  """
  use Phoenix.Component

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
end
