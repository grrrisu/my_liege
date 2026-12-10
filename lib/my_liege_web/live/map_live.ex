defmodule MyLiegeWeb.MapLive do
  use MyLiegeWeb, :live_view

  def render(assigns) do
    ~H"""
    <div id="game" class="grid h-screen map-grid">
      <div id="timer" class="col-span-full min-h-0 overflow-hidden">
        <svg class="block size-full" viewBox="0 0 2172 724" preserveAspectRatio="xMidYMid slice">
          <image href={~p"/images/seasons_cut2.png"} width="2172" height="724" />
          <image href={~p"/images/sun.png"} x="1000" y="305" width="50" height="50" />
        </svg>
      </div>
      <div id="left">
        <.side_section title="Actions" class="ml-1">
          Some actions here
        </.side_section>
      </div>
      <div id="map" class="min-h-0 min-w-0 overflow-hidden section-border section-border--top-only">
        <svg class="block size-full" viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">
          <image href={~p"/images/landscape_4c.png"} width="1600" height="900" />
        </svg>
      </div>
      <div id="right">
        <.side_section title="Information" class="mr-1">
          Some information here
        </.side_section>
      </div>
      <div id="footer" class="col-span-full border mx-1 mb-1">
        <div class="section-border">
          Footer
        </div>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :class, :string, default: ""
  slot :inner_block, required: true

  def side_section(assigns) do
    ~H"""
    <div class={["section-border section-border--no-bottom flex flex-col", @class]}>
      <div class="flex justify-between items-center">
        <img src={~p"/images/deco_top_left.png"} />
        <div>
          <h1>{@title}</h1>
        </div>
        <img src={~p"/images/deco_top_right.png"} />
      </div>
      <div class="p-3">
        {render_slot(@inner_block)}
      </div>
      <img src={~p"/images/deco_bottom.png"} class="mt-auto" />
    </div>
    """
  end
end
