defmodule MyLiegeWeb.ThemeLiveTest do
  use MyLiegeWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders every showcase section", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/theme")

    for id <-
          ~w(theme-typography theme-colors custom-colors mana-colors theme-buttons theme-badges theme-alerts theme-form theme-card) do
      assert has_element?(view, "#theme-showcase ##{id}")
    end
  end

  test "shows a swatch for theme and custom colours", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/theme")

    assert has_element?(view, "#swatch-primary.bg-primary")
    assert has_element?(view, "#swatch-royal-plum span.bg-royal-plum")
    assert has_element?(view, "#mana-red .bg-mana-red")
  end

  test "the header has the site name and the page links", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/theme")

    for id <- ~w(site-home nav-game nav-map nav-theme) do
      assert has_element?(view, "#site-header ##{id}")
    end
  end
end
