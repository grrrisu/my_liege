defmodule MyLiegeWeb.ThemeLive do
  @moduledoc """
  A reference page showing the daisyUI theme and the custom colours.
  """
  use MyLiegeWeb, :live_view

  alias MyLiege.Engine.Pentagon

  # Full class names are spelled out so Tailwind finds them when scanning the source.
  @theme_swatches [
    {"primary", "bg-primary text-primary-content"},
    {"secondary", "bg-secondary text-secondary-content"},
    {"accent", "bg-accent text-accent-content"},
    {"neutral", "bg-neutral text-neutral-content"},
    {"info", "bg-info text-info-content"},
    {"success", "bg-success text-success-content"},
    {"warning", "bg-warning text-warning-content"},
    {"error", "bg-error text-error-content"},
    {"base-50", "bg-base-50 text-base-content"},
    {"base-100", "bg-base-100 text-base-content"},
    {"base-200", "bg-base-200 text-base-content"},
    {"base-300", "bg-base-300 text-base-content"}
  ]

  @custom_swatches [
    {"parchment", "bg-parchment"},
    {"vellum", "bg-vellum"},
    {"aged-paper", "bg-aged-paper"},
    {"paper-light", "bg-paper-light"},
    {"ink", "bg-ink"},
    {"ink-soft", "bg-ink-soft"},
    {"gold", "bg-gold"},
    {"gold-dark", "bg-gold-dark"},
    {"terracotta", "bg-terracotta"},
    {"olive", "bg-olive"},
    {"heraldic-blue", "bg-heraldic-blue"},
    {"wine", "bg-wine"},
    {"royal-plum", "bg-royal-plum"}
  ]

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Theme")
     |> assign(:theme_swatches, @theme_swatches)
     |> assign(:custom_swatches, @custom_swatches)
     |> assign(:mana_colours, Pentagon.colours())}
  end

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div id="theme-showcase" class="space-y-10">
        <header>
          <p class="text-xs font-semibold uppercase tracking-widest text-ink-soft">Reference</p>
          <h1 class="text-3xl font-semibold">The myliege theme</h1>
        </header>

        <section id="theme-typography" class="space-y-3">
          <h2 class="text-lg font-semibold">Typography</h2>
          <p class="text-sm text-ink-soft">
            Grenze Gotisch (<code>font-gothic</code>) for h1 and h2; Alegreya (<code>font-body</code>) for everything else.
          </p>
          <div class="space-y-1 font-gothic">
            <p class="text-4xl font-light">Light 300: By the grace of the Crown</p>
            <p class="text-4xl font-normal">Regular 400: By the grace of the Crown</p>
            <p class="text-4xl font-semibold">Semibold 600: By the grace of the Crown</p>
            <p class="text-4xl font-black">Black 900: By the grace of the Crown</p>
          </div>
          <div class="max-w-prose space-y-1">
            <p>
              Body text: the granary holds what the harvest gave, and the <em>king's men</em>
              count it twice. <strong>Bold</strong>, <em>italic</em>.
            </p>
            <p>Numbers: food 124 · gold 1,080 · week 48 · 20.0%</p>
          </div>
        </section>

        <section id="theme-colors" class="space-y-3">
          <h2 class="text-lg font-semibold">Theme colours</h2>
          <div class="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-4">
            <div
              :for={{name, classes} <- @theme_swatches}
              id={"swatch-#{name}"}
              class={["rounded-box flex h-20 items-end p-3 font-medium", classes]}
            >
              {name}
            </div>
          </div>
        </section>

        <section id="custom-colors" class="space-y-3">
          <h2 class="text-lg font-semibold">Custom colours</h2>
          <div class="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
            <div
              :for={{name, classes} <- @custom_swatches}
              id={"swatch-#{name}"}
              class="flex items-center gap-3"
            >
              <span class={["size-10 shrink-0 rounded-selector border border-ink/30", classes]} />
              <span class="text-sm">{name}</span>
            </div>
          </div>
        </section>

        <section id="mana-colors" class="space-y-3">
          <h2 class="text-lg font-semibold">Mana colours</h2>
          <div class="grid grid-cols-5 gap-2">
            <div :for={colour <- @mana_colours} id={"mana-#{colour}"} class="space-y-1 text-center">
              <div class={["rounded-box h-16", mana_bg(colour)]} />
              <span class="text-sm">{colour}</span>
            </div>
          </div>
        </section>

        <section id="theme-manameter" class="space-y-3">
          <h2 class="text-lg font-semibold">Manameter</h2>
          <div class="flex gap-6">
            <.manameter
              id="showcase-manameter-even"
              manameter={
                %MyLiege.Engine.Manameter{red: 200, blue: 200, green: 200, yellow: 200, violet: 200}
              }
            />
            <.manameter
              id="showcase-manameter-uneven"
              manameter={
                %MyLiege.Engine.Manameter{red: 400, blue: 50, green: 250, yellow: 200, violet: 100}
              }
            />
          </div>
        </section>

        <section id="theme-buttons" class="space-y-3">
          <h2 class="text-lg font-semibold">Buttons</h2>
          <div class="flex flex-wrap gap-2">
            <button class="btn btn-primary">Primary</button>
            <button class="btn btn-secondary">Secondary</button>
            <button class="btn btn-accent">Accent</button>
            <button class="btn btn-neutral">Neutral</button>
            <button class="btn btn-outline">Outline</button>
            <button class="btn btn-ghost">Ghost</button>
          </div>
        </section>

        <section id="theme-badges" class="space-y-3">
          <h2 class="text-lg font-semibold">Badges</h2>
          <div class="flex flex-wrap gap-2">
            <span class="badge badge-info">info</span>
            <span class="badge badge-success">success</span>
            <span class="badge badge-warning">warning</span>
            <span class="badge badge-error">error</span>
          </div>
        </section>

        <section id="theme-alerts" class="space-y-2">
          <h2 class="text-lg font-semibold">Alerts</h2>
          <div role="alert" class="alert alert-info">
            <.icon name="hero-information-circle" class="size-5" /> The harvest is in.
          </div>
          <div role="alert" class="alert alert-success">
            <.icon name="hero-check-circle" class="size-5" /> The granary is stocked.
          </div>
          <div role="alert" class="alert alert-warning">
            <.icon name="hero-exclamation-triangle" class="size-5" /> Granary nearly full.
          </div>
          <div role="alert" class="alert alert-error">
            <.icon name="hero-x-circle" class="size-5" /> The liege grows suspicious.
          </div>
        </section>

        <div class="grid gap-6 md:grid-cols-2">
          <section id="theme-form" class="space-y-3">
            <h2 class="text-lg font-semibold">Form</h2>
            <.input
              name="showcase_name"
              id="showcase-name"
              value=""
              label="Name"
              placeholder="Your name"
            />
            <label class="flex items-center gap-2">
              <input type="checkbox" class="checkbox checkbox-primary" checked /> Sworn fealty
            </label>
            <input type="range" class="range range-accent range-sm" value="60" />
          </section>

          <section id="theme-card" class="card border-2 border-ink/20 bg-base-100">
            <div class="card-body">
              <h2 class="card-title">A charter</h2>
              <p class="text-ink-soft">Card on base-100 with body text in ink-soft.</p>
              <div class="card-actions justify-end">
                <button class="btn btn-primary">Seal</button>
              </div>
            </div>
          </section>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
