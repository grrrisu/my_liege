defmodule MyLiegeWeb.MapLive do
  use MyLiegeWeb, :live_view

  def render(assigns) do
    ~H"""
    <div id="game" class="grid h-screen game-shell">
      <div id="timer" class="col-span-full min-h-0 overflow-hidden border">
        <svg class="block size-full" viewBox="0 0 2172 724" preserveAspectRatio="xMidYMid slice">
          <image href={~p"/images/seasons_cut2.png"} width="2172" height="724" />
          <image href={~p"/images/sun.png"} x="1000" y="305" width="50" height="50" />
        </svg>
      </div>
      <div id="left" class="border">left</div>
      <div id="map" class="min-h-0 min-w-0 overflow-hidden border">
        <svg class="block size-full" viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">
          <image href={~p"/images/landscape_4c.png"} width="1600" height="900" />
          <%!-- <image href={~p"/images/buildings/farm-1d.png"} x="410" y="285" width="180" />
          <image href={~p"/images/buildings/tower3.png"} x="650" y="190" width="150" />
          <image href={~p"/images/buildings/monastry-1a.png"} x="950" y="290" width="80" />
          <image href={~p"/images/buildings/tavern-1a.png"} x="750" y="400" width="80" />
          <image href={~p"/images/buildings/market-1a.png"} x="650" y="380" width="80" />
          <image href={~p"/images/buildings/watchtower-1a.png"} x="930" y="420" width="80" /> --%>
        </svg>
      </div>
      <div id="right" class="border">right</div>
      <div id="footer" class="col-span-full border">footer</div>
    </div>
    """
  end
end
