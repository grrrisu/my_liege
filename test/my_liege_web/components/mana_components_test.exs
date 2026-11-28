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
end
