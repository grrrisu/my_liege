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
        <div class="section-border section-border--no-bottom ml-1">
          <div class="section-content">
            <h1>Actions</h1>
          </div>
        </div>
      </div>
      <div id="map" class="min-h-0 min-w-0 overflow-hidden section-border section-border--top-only">
        <svg class="block size-full" viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">
          <image href={~p"/images/landscape_4c.png"} width="1600" height="900" />
        </svg>
      </div>
      <div id="right">
        <div class="section-border section-border--no-bottom mr-1">
          <div class="section-content">
            <h1>Information</h1>
          </div>
        </div>
      </div>
      <div id="footer" class="col-span-full border mx-1 mb-1">
        <div class="section-border">
          Footer
        </div>
      </div>
    </div>
    """
  end
end
