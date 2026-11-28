defmodule MyLiegeWeb.GameLive do
  @moduledoc "Bare play screen: game state, placing workers, building, and running the next week."
  use MyLiegeWeb, :live_view

  alias MyLiege.Engine.{Config, Fixed, Forecast, Game, Pentagon, Place}
  alias MyLiege.Engine.Place.{Blueprint, Building, Expedition, Project, Trade}

  alias MyLiege.Engine.Rules.{
    Bandits,
    Construction,
    Demands,
    Grace,
    Inventions,
    Placement,
    Requirements,
    Taxes,
    Trades,
    Training
  }

  alias MyLiege.Reporting

  @impl true
  def mount(_params, _session, socket) do
    game = Game.new(Config.from_csv())

    {:ok,
     socket
     |> assign(:selected, nil)
     |> assign(:reports, [Game.report(game)])
     |> assign_game(game)}
  end

  @impl true
  def handle_event("next_week", _params, socket) do
    case Game.run_week(socket.assigns.game) do
      {:ok, report, game} ->
        {:noreply,
         socket
         |> clear_flash()
         |> put_week_info(socket.assigns.game, report)
         |> assign(:selected, nil)
         |> update(:reports, &[report | &1])
         |> assign_game(game)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  def handle_event("download_csv", _params, socket) do
    %{game: game, reports: reports} = socket.assigns

    {:noreply,
     push_event(socket, "download_csv", %{
       filename: "my_liege_seed_#{game.seed}_week_#{game.week}.csv",
       content: reports |> Enum.reverse() |> Reporting.to_csv()
     })}
  end

  def handle_event("select_worker", %{"id" => id}, socket) do
    id = parse_id(id)
    selected = if socket.assigns.selected == id, do: nil, else: id
    {:noreply, assign(socket, :selected, selected)}
  end

  def handle_event("place", %{"building" => place_id}, socket) do
    %{game: game, selected: worker_id} = socket.assigns
    result = Game.place_worker(game, worker_id, parse_id(place_id))
    {:noreply, apply_result(socket, result)}
  end

  def handle_event("unplace", _params, socket) do
    %{game: game, selected: worker_id} = socket.assigns
    result = Game.unplace_worker(game, worker_id)
    {:noreply, apply_result(socket, result)}
  end

  def handle_event("build", %{"type" => type}, socket) do
    type = Enum.find(Blueprint.building_types(), &(Atom.to_string(&1) == type))
    result = Game.construct(socket.assigns.game, type)
    {:noreply, apply_result(socket, result)}
  end

  def handle_event("start_invention", %{"type" => type}, socket) do
    type = Enum.find(Inventions.types(), &(Atom.to_string(&1) == type))
    {:noreply, apply_result(socket, Game.start_invention(socket.assigns.game, type))}
  end

  def handle_event("start_book", %{"colour" => colour}, socket) do
    colour = Enum.find(Pentagon.colours(), &(Atom.to_string(&1) == colour))
    {:noreply, apply_result(socket, Game.start_book(socket.assigns.game, colour))}
  end

  def handle_event("decide_tax", %{"pay" => pay}, socket) do
    result = Game.decide_tax(socket.assigns.game, pay == "true")
    {:noreply, apply_result(socket, result)}
  end

  def handle_event("decide_demand", %{"deliver" => deliver}, socket) do
    result = Game.decide_demand(socket.assigns.game, deliver == "true")
    {:noreply, apply_result(socket, result)}
  end

  def handle_event("refuse_project", _params, socket) do
    {:noreply, apply_result(socket, Game.refuse_project(socket.assigns.game))}
  end

  # ordering a building changes the current week's report (gold spent on buildings)
  defp apply_result(socket, {:ok, game}) do
    socket
    |> clear_flash()
    |> assign(:selected, nil)
    |> update(:reports, fn [_current | earlier] -> [Game.report(game) | earlier] end)
    |> assign_game(game)
  end

  defp apply_result(socket, {:error, reason}) do
    put_flash(socket, :error, error_message(reason))
  end

  # `before` is the game before the week ran: it still holds the amounts that were due
  defp put_week_info(socket, before, report) do
    messages =
      [
        report.tax == :missed &&
          "The tax of #{units(before.tax_due)} gold couldn't be paid: not enough gold.",
        report.demand_outcome == :missed &&
          "The king's demand for #{units(before.demand.amount)} #{before.demand.product} " <>
            "couldn't be delivered: #{missed_reason(before.demand)}.",
        report.tax_due &&
          "The village was counted: #{units(report.tax_due)} gold tax due in week " <>
            "#{Taxes.next_due_week(report.week, before.config)}.",
        king_took(report.king_took),
        bandits_message(before, report),
        haul_message(report.haul),
        report.suspicion_miss &&
          "The king's suspicion reached its threshold: it counts as a miss, and it halves.",
        unlocked_message(report.places_unlocked),
        report.demand &&
          "The king demands #{units(report.demand.amount)} #{report.demand.product} " <>
            "by week #{report.demand.due_week}."
      ]
      |> Enum.filter(& &1)

    if messages == [], do: socket, else: put_flash(socket, :info, Enum.join(messages, " "))
  end

  defp bandits_message(_before, %{bandit_raid: :robbed} = report),
    do: "Bandits raided the village and took #{units(report.gold_robbed)} gold."

  defp bandits_message(_before, %{bandit_raid: :repelled}),
    do: "Bandits raided the village but were repelled: nothing was lost."

  defp bandits_message(before, report) do
    report.bandits_weeks_to_raid && not Bandits.on_their_way?(before.bandits) &&
      "Bandits have set out: they raid in week #{report.week + report.bandits_weeks_to_raid}."
  end

  defp king_took(%{gold: 0, food: 0}), do: false

  defp king_took(%{gold: gold, food: food}) do
    taken =
      [gold > 0 && "#{units(gold)} gold", food > 0 && "#{units(food)} food"]
      |> Enum.filter(& &1)
      |> Enum.join(" and ")

    "The king took #{taken}."
  end

  defp missed_reason(demand) do
    if Demands.project?(demand),
      do: "the project didn't reach its target",
      else: "not enough #{demand.product}"
  end

  defp error_message(:no_project), do: "There is no open project to refuse."
  defp error_message(:full), do: "That building is full."
  defp error_message(:unknown_worker), do: "Select a worker first."
  defp error_message(:unknown_place), do: "Unknown place."
  defp error_message(:unknown_type), do: "Unknown building type."
  defp error_message(:unknown_colour), do: "Unknown colour."
  defp error_message(:unknown_invention), do: "Unknown invention."

  defp error_message(:locked), do: "Still locked: it needs what the lock shows."
  defp error_message(:already_invented), do: "That has already been invented."
  defp error_message(:already_open), do: "That invention is already being worked on."
  defp error_message(:not_enough_gold), do: "Not enough gold to build."
  defp error_message(:tax_undecided), do: "Decide whether to pay the tax first."
  defp error_message(:game_over), do: "The game is over."
  defp error_message(:finished), do: "The game has ended."
  defp error_message(:no_tax_due), do: "No tax payment is due next week."
  defp error_message(:demand_undecided), do: "Decide whether to deliver the king's demand first."
  defp error_message(:no_demand_due), do: "No demand is due next week."
  defp error_message(:already_trained), do: "That worker is already trained."
  defp error_message(:travelling), do: "That worker is still travelling."

  defp error_message(:below_threshold),
    do: "That worker's colour has too small a share of the Manameter to train."

  defp parse_id(id) do
    case Integer.parse(id) do
      {id, ""} -> id
      _ -> nil
    end
  end

  defp assign_game(socket, game) do
    decision_due? = Game.tax_decision_due?(game)
    demand_due? = Game.demand_decision_due?(game)

    socket
    |> assign(:game, game)
    |> assign(:report, Game.report(game))
    |> assign(:forecast, %{
      food: Forecast.food(game),
      gold: Forecast.gold(game),
      tax: Forecast.next_tax(game),
      demand: Forecast.demand(game),
      bandits: Forecast.bandits(game)
    })
    |> assign(:tax_decision_due?, decision_due?)
    |> assign(:demand_decision_due?, demand_due?)
    |> assign(:project_refusable?, Game.project_refusable?(game))
    |> assign(:project, Demands.project(game.demand, game.places))
    |> assign(:won?, Game.won?(game))
    |> assign(
      :blocked?,
      game.game_over or game.week >= Game.last_week(game) or
        (decision_due? and is_nil(game.pay_tax)) or
        (demand_due? and is_nil(game.deliver_demand))
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="space-y-8">
        <div>
          <h1 id="week" class="text-2xl font-semibold">Week {@game.week}</h1>
          <p id="seed" class="text-sm opacity-60">Seed {@game.seed}</p>
        </div>

        <p
          :if={@won?}
          id="congratulations"
          class="rounded-box bg-success px-4 py-3 font-semibold text-success-content"
        >
          Congratulations, my liege! Your village has lasted {@game.config.game_years} years.
        </p>

        <div class="grid gap-10 lg:grid-cols-2">
          <div id="column-village" class="space-y-8">
            <.village game={@game} selected={@selected} blocked?={@blocked?} />
            <.build_buttons game={@game} selected={@selected} />
          </div>

          <div id="column-state" class="space-y-8">
            <section id="manameter">
              <h2 class="mb-2 font-semibold">Manameter</h2>
              <div class="flex gap-4">
                <div :for={colour <- Pentagon.colours()} id={"share-#{colour}"} class="text-center">
                  <div class={["mx-auto h-8 w-8 rounded", mana_bg(colour)]}></div>
                  <div class="mt-1 text-sm tabular-nums">
                    {@game.manameter |> Map.fetch!(colour) |> per_mille()}
                  </div>
                </div>
              </div>
            </section>

            <section id="stocks">
              <h2 class="mb-2 font-semibold">Stocks</h2>
              <table class="text-sm tabular-nums">
                <tr :for={product <- Blueprint.goods()} id={"stock-#{product}"}>
                  <td class="pr-4">{product}</td>
                  <td class="text-right">{@game.stocks |> Map.fetch!(product) |> units()}</td>
                  <td :if={product == :gold} id="protected-gold" class="pl-4 opacity-70">
                    protected {units(@report.bandit_protected)}
                  </td>
                  <td
                    :if={product in [:food, :gold] and Map.fetch!(@forecast, product)}
                    id={"forecast-#{product}"}
                    class="pl-4"
                    title="change in the last week; forecast if nothing changes"
                  >
                    <.stock_forecast forecast={Map.fetch!(@forecast, product)} week={@game.week} />
                  </td>
                </tr>
              </table>
              <p id="books-held" class="mt-2 flex flex-wrap items-center gap-3 text-sm tabular-nums">
                <span>books</span>
                <span
                  :for={colour <- Pentagon.colours()}
                  id={"books-#{colour}"}
                  class="inline-flex items-center gap-1"
                >
                  <span class={["inline-block h-3 w-3 rounded-sm", mana_bg(colour)]}></span>
                  {Map.fetch!(@game.books, colour)}
                </span>
              </p>
              <p id="suspicion" class="mt-1 text-sm tabular-nums">
                king's suspicion {@game.suspicion} of {@game.config.king_suspicion_threshold}
                <span :if={last_haul(@reports)} id="suspicion-last-haul" class="opacity-60">
                  ({signed_count(last_haul(@reports).haul.suspicion_change)} at the last haul, week {last_haul(
                    @reports
                  ).week})
                </span>
              </p>
              <div :if={@game.inventions != []} id="inventions-made" class="mt-1 text-sm">
                <span>invented</span>
                <span
                  :for={type <- invented(@game)}
                  id={"invented-#{type}"}
                  class="ml-3 inline-flex items-center gap-1"
                >
                  <span class={[
                    "inline-block h-3 w-3 rounded-sm",
                    type |> type_colour() |> mana_bg()
                  ]}></span>
                  {invention_name(type)}: {effect_text(Inventions.effect(type, @game.config))}
                </span>
              </div>
              <p :if={@report.granary_working} id="granary-working" class="mt-1 text-sm">
                granaries: {units(@report.food_protected)} of {units(@report.food_left)} food protected, upkeep {units(
                  @report.culture_upkeep
                )} culture
              </p>
              <.happiness happiness={@report.happiness} />
            </section>

            <.bandits game={@game} report={@report} forecast={@forecast.bandits} />

            <section id="taxes">
              <h2 class="mb-2 font-semibold">Taxes</h2>
              <p
                :if={Grace.in_grace?(@game.week + 1, @game.config)}
                id="grace-period"
                class="mb-2 text-sm font-semibold text-success"
              >
                Grace period: no taxes and no demands until the end of week {Grace.last_week(
                  @game.config
                )}.
              </p>
              <p :if={@game.game_over} id="game-over" class="mb-2 font-semibold text-error">
                Game over: too many missed payments and demands.
              </p>
              <div :if={@game.tax_due} id="tax-due" class="flex items-center gap-3 text-sm">
                <span class="tabular-nums">
                  {units(@game.tax_due)} gold due in week {Taxes.next_due_week(
                    @game.week,
                    @game.config
                  )}
                </span>
                <span :if={@tax_decision_due?} id="tax-decision" class="flex items-center gap-2">
                  <button
                    id="pay-tax"
                    phx-click="decide_tax"
                    phx-value-pay="true"
                    class={[
                      "rounded border px-2 py-0.5 text-sm",
                      if(@game.pay_tax == true,
                        do: "bg-neutral text-neutral-content hover:bg-ink-soft",
                        else: "hover:bg-base-200"
                      )
                    ]}
                  >
                    Pay
                  </button>
                  <button
                    id="skip-tax"
                    phx-click="decide_tax"
                    phx-value-pay="false"
                    class={[
                      "rounded border px-2 py-0.5 text-sm",
                      if(@game.pay_tax == false,
                        do: "bg-neutral text-neutral-content hover:bg-ink-soft",
                        else: "hover:bg-base-200"
                      )
                    ]}
                  >
                    Skip
                  </button>
                  <span :if={is_nil(@game.pay_tax)} class="font-semibold text-error">
                    decide before the next week
                  </span>
                </span>
              </div>
              <p :if={!@game.tax_due} class="text-sm opacity-60">
                Next count in week {Taxes.next_due_week(@game.week, @game.config) -
                  @game.config.king_tax_count_lead_weeks}
              </p>
              <p :if={@forecast.tax} id="forecast-tax" class="mt-1 text-sm tabular-nums">
                <span class="opacity-70">
                  Next tax: {if(@forecast.tax.counted?, do: "", else: "at least ")}{units(
                    @forecast.tax.amount
                  )} gold in week {@forecast.tax.due_week}.
                </span>
                <span :if={@forecast.tax.expected_gold} class="opacity-70">
                  Expected gold by then: {units(@forecast.tax.expected_gold)}.
                </span>
                <span
                  :if={@forecast.tax.expected_gold}
                  id="forecast-tax-outcome"
                  class={[
                    "font-semibold",
                    if(@forecast.tax.shortfall > 0, do: "text-error", else: "text-success")
                  ]}
                >
                  {if(@forecast.tax.shortfall > 0,
                    do: "Short by #{units(@forecast.tax.shortfall)}",
                    else: "Covered"
                  )}
                </span>
              </p>
              <p id="tax-misses" class="text-sm tabular-nums">
                Missed payments and demands: {@game.misses} (forgiven: {@game.config.king_misses_forgiven})
              </p>
            </section>

            <section id="demands">
              <h2 class="mb-2 font-semibold">The king's demands</h2>
              <div
                :if={Demands.project?(@game.demand)}
                id="project"
                class="flex flex-wrap items-center gap-3 text-sm"
              >
                <span :if={@project} class="tabular-nums">
                  Project: {units(@project.progress)}/{units(@game.demand.amount)} {@game.demand.product} by week {@game.demand.due_week}, {@game.workers
                  |> Place.workers_at(@project.id)
                  |> length()} worker(s) on it
                </span>
                <span :if={!@project} class="tabular-nums">
                  Project: {units(@game.demand.amount)} {@game.demand.product} by week {@game.demand.due_week}
                </span>
                <button
                  :if={@project_refusable?}
                  id="refuse-project"
                  phx-click="refuse_project"
                  class="rounded border px-2 py-0.5 text-sm hover:bg-base-200"
                >
                  Refuse
                </button>
                <span
                  :if={@game.deliver_demand == false}
                  id="project-refused"
                  class="font-semibold text-error"
                >
                  refused: counts as a miss next week
                </span>
              </div>
              <div
                :if={@game.demand && !Demands.project?(@game.demand)}
                id="demand"
                class="flex items-center gap-3 text-sm"
              >
                <span class="tabular-nums">
                  {units(@game.demand.amount)} {@game.demand.product} due in week {@game.demand.due_week}
                </span>
                <span :if={@demand_decision_due?} id="demand-decision" class="flex items-center gap-2">
                  <button
                    id="deliver-demand"
                    phx-click="decide_demand"
                    phx-value-deliver="true"
                    class={[
                      "rounded border px-2 py-0.5 text-sm",
                      if(@game.deliver_demand == true,
                        do: "bg-neutral text-neutral-content hover:bg-ink-soft",
                        else: "hover:bg-base-200"
                      )
                    ]}
                  >
                    Deliver
                  </button>
                  <button
                    id="refuse-demand"
                    phx-click="decide_demand"
                    phx-value-deliver="false"
                    class={[
                      "rounded border px-2 py-0.5 text-sm",
                      if(@game.deliver_demand == false,
                        do: "bg-neutral text-neutral-content hover:bg-ink-soft",
                        else: "hover:bg-base-200"
                      )
                    ]}
                  >
                    Refuse
                  </button>
                  <span :if={is_nil(@game.deliver_demand)} class="font-semibold text-error">
                    decide before the next week
                  </span>
                </span>
              </div>
              <p
                :if={@forecast.demand && @forecast.demand.expected}
                id="forecast-demand"
                class="mt-1 text-sm tabular-nums"
                title="change in the last week, repeated until the deadline"
              >
                <span class="opacity-70">
                  Expected by week {@forecast.demand.due_week}: {units(@forecast.demand.expected)}/{units(
                    @forecast.demand.amount
                  )}.
                </span>
                <span
                  id="forecast-demand-outcome"
                  class={[
                    "font-semibold",
                    if(@forecast.demand.met?, do: "text-success", else: "text-error")
                  ]}
                >
                  {if(@forecast.demand.met?, do: "Will be met", else: "Will fall short")}
                </span>
              </p>
              <p :if={!@game.demand} class="text-sm opacity-60">No open demand.</p>
            </section>

            <section id="last-week">
              <h2 class="mb-2 font-semibold">Week {@report.week}</h2>
              <table class="text-sm tabular-nums">
                <tr>
                  <td class="pr-4">production</td>
                  <td>
                    <span :for={product <- Blueprint.goods()} class="mr-3">
                      {product} {@report.production |> Map.fetch!(product) |> units()}
                    </span>
                  </td>
                </tr>
                <tr>
                  <td class="pr-4">mana</td>
                  <td>
                    <span
                      :for={colour <- Pentagon.colours()}
                      class="mr-3 inline-flex items-center gap-1"
                    >
                      <span class={["inline-block h-3 w-3 rounded-sm", mana_bg(colour)]}></span>
                      {Map.fetch!(@report.mana, colour)}
                    </span>
                  </td>
                </tr>
                <tr id="food-left">
                  <td class="pr-4">food left</td>
                  <td>
                    {units(@report.food_left)}
                    <span :if={@report.food_short} class="ml-2 font-semibold text-error">short</span>
                  </td>
                </tr>
                <tr id="newborn">
                  <td class="pr-4">newborn</td>
                  <td>
                    <span
                      :if={@report.newborn}
                      class={["inline-block h-5 w-5 rounded-sm", mana_bg(@report.newborn.colour)]}
                      title={@report.newborn.colour}
                    ></span>
                    <span :if={!@report.newborn}>none</span>
                  </td>
                </tr>
                <tr :if={@report.tax_due} id="tax-counted">
                  <td class="pr-4">tax counted</td>
                  <td>{units(@report.tax_due)} gold</td>
                </tr>
                <tr :if={@report.tax} id="tax-outcome">
                  <td class="pr-4">tax</td>
                  <td class={[@report.tax != :paid && "font-semibold text-error"]}>
                    {@report.tax}
                  </td>
                </tr>
                <tr :if={@report.demand} id="demand-made">
                  <td class="pr-4">king demands</td>
                  <td>{units(@report.demand.amount)} {@report.demand.product}</td>
                </tr>
                <tr :if={@report.demand_outcome} id="demand-outcome">
                  <td class="pr-4">demand</td>
                  <td class={[@report.demand_outcome != :delivered && "font-semibold text-error"]}>
                    {@report.demand_outcome}
                  </td>
                </tr>
              </table>
            </section>

            <button
              id="download-csv"
              phx-click="download_csv"
              phx-hook=".DownloadCsv"
              class="rounded border px-4 py-2 text-sm hover:bg-base-200"
            >
              Download CSV report
            </button>
          </div>
        </div>
        <script :type={Phoenix.LiveView.ColocatedHook} name=".DownloadCsv">
          export default {
            mounted() {
              this.handleEvent("download_csv", ({filename, content}) => {
                const url = URL.createObjectURL(new Blob([content], {type: "text/csv"}))
                const link = document.createElement("a")
                link.href = url
                link.download = filename
                link.click()
                URL.revokeObjectURL(url)
              })
            }
          }
        </script>
      </div>
    </Layouts.app>
    """
  end

  attr :game, Game, required: true
  attr :selected, :integer, default: nil
  attr :blocked?, :boolean, required: true

  defp village(assigns) do
    ~H"""
    <section id="buildings">
      <h2 class="mb-2 font-semibold">Buildings and workers</h2>
      <p class="mb-2 text-sm opacity-60">
        Click a worker to select it, then place it in a building.
      </p>
      <div class="space-y-2">
        <div
          :for={place <- @game.places}
          id={"building-#{place.id}"}
          class="flex flex-wrap items-center gap-3"
        >
          <div class={["h-4 w-4 rounded-sm", place |> card_colour() |> mana_bg()]}></div>
          <span class="min-w-24 text-sm">
            {place_name(place)}<span :if={site?(place)} class="opacity-60"> site</span>
          </span>
          <span class="w-10 text-sm tabular-nums">
            {workers_label(@game, place)}
          </span>
          <.worker
            :for={worker <- Place.workers_at(@game.workers, place.id)}
            worker={worker}
            selected={@selected == worker.id}
          />
          <span
            :if={farm?(place) && farm_bonus(@game)}
            id={"farm-bonus-#{place.id}"}
            class="text-sm tabular-nums"
            title="the inventions' bonus on every farm worker's output"
          >
            {farm_bonus(@game)}
          </span>
          <span
            :if={book?(place)}
            id={"book-#{place.id}"}
            class="text-sm tabular-nums opacity-60"
          >
            progress {units(place.progress)}/{units(place.target)} knowledge
          </span>
          <span
            :if={trade?(place)}
            id={"route-#{place.id}"}
            class="text-sm tabular-nums opacity-60"
          >
            last week paid {units(@game.report.gold_to_trade)} gold, brought {units(
              @game.report.food_from_trade
            )} food
          </span>
          <span
            :if={trade?(place) && route_price(place, @game, @selected)}
            id={"route-price-#{place.id}"}
            class="text-sm tabular-nums"
          >
            this worker would pay {route_price(place, @game, @selected)} gold a week
          </span>
          <span
            :if={expedition?(place)}
            id={"camp-#{place.id}"}
            class="text-sm tabular-nums opacity-60"
          >
            bag {units(place.bag)} food, next haul after {@game.config.expedition_hunting_haul_weeks -
              place.weeks} more hunting week(s)
          </span>
          <span
            :if={invention?(place)}
            id={"invention-#{place.id}"}
            class="text-sm tabular-nums opacity-60"
          >
            progress {units(place.progress)}/{units(place.target)} knowledge
          </span>
          <span
            :if={demand_project?(place)}
            id={"demand-project-#{place.id}"}
            class="text-sm tabular-nums opacity-60"
          >
            progress {units(place.progress)}/{units(place.target)}, by week {elem(place.gives, 1)}
          </span>
          <span
            :if={site?(place)}
            id={"site-#{place.id}"}
            class="text-sm tabular-nums opacity-60"
          >
            builders arrived {@game.workers |> Construction.arrived(place.id) |> length()}/{@game.config.build_capacity},
            progress {place.progress}/{@game.config.build_work}
          </span>
          <span
            :for={worker <- Place.workers_at(@game.workers, place.id)}
            :if={worker.training_started}
            id={"training-#{worker.id}"}
            class="text-sm opacity-60"
          >
            trained after week {Training.last_week(worker.training_started, @game.config)}
          </span>
          <button
            :if={@selected}
            id={"place-#{place.id}"}
            phx-click="place"
            phx-value-building={place.id}
            class="rounded border px-2 py-0.5 text-sm hover:bg-base-200"
          >
            Place here
          </button>
        </div>
        <div
          :for={type <- closed_places(@game)}
          id={"closed-#{type}"}
          class="flex flex-wrap items-center gap-3 opacity-60"
          title={locked_title(type, @game)}
        >
          <div class={["h-4 w-4 rounded-sm", type |> type_colour() |> mana_bg()]}></div>
          <span class="min-w-24 text-sm">{route_or_camp_name(type)}</span>
          <.locked type={type} game={@game} />
        </div>
        <div id="unplaced" class="flex flex-wrap items-center gap-3">
          <div class="h-4 w-4"></div>
          <span class="w-24 text-sm">unplaced</span>
          <span class="w-10 text-sm tabular-nums">{@game.workers |> Place.workers_at(nil) |> length()}</span>
          <.worker
            :for={worker <- Place.workers_at(@game.workers, nil)}
            worker={worker}
            selected={@selected == worker.id}
          />
          <button
            :if={@selected}
            id="unplace"
            phx-click="unplace"
            class="rounded border px-2 py-0.5 text-sm hover:bg-base-200"
          >
            Take out
          </button>
        </div>
      </div>
      <button
        id="next-week"
        phx-click="next_week"
        disabled={@blocked?}
        class="mt-4 rounded bg-primary px-4 py-2 text-primary-content hover:bg-royal-plum disabled:opacity-40"
      >
        Next week
      </button>
    </section>
    """
  end

  attr :game, Game, required: true
  attr :selected, :integer, default: nil

  defp build_buttons(assigns) do
    assigns = assign(assigns, :affordable?, Game.can_afford_building?(assigns.game))

    ~H"""
    <section id="build">
      <h2 class="mb-2 font-semibold">Build</h2>
      <p id="build-cost" class="mb-2 text-sm opacity-60">
        Every building costs {@game |> Game.build_cost() |> units()} gold.
      </p>
      <div class="flex flex-wrap gap-2">
        <button
          :for={type <- Blueprint.building_types()}
          id={"build-#{type}"}
          phx-click="build"
          phx-value-type={type}
          disabled={!@affordable? or missing(type, @game) != []}
          title={locked_title(type, @game)}
          class="inline-flex items-center gap-2 rounded border px-2 py-1 text-sm hover:bg-base-200 disabled:cursor-not-allowed disabled:opacity-40 disabled:hover:bg-transparent"
        >
          <span class={["inline-block h-3 w-3 rounded-sm", type |> type_colour() |> mana_bg()]}></span>
          {type}
          <.locked type={type} game={@game} />
        </button>
      </div>
      <section id="inventions">
        <h2 class="mt-4 mb-2 font-semibold">Inventions</h2>
        <p class="mb-2 text-sm opacity-60">
          Free to start; one project per invention; each is invented once.
        </p>
        <div class="space-y-1">
          <div
            :for={type <- Inventions.types()}
            id={"invention-#{type}"}
            class="flex flex-wrap items-center gap-2 text-sm"
          >
            <span class={["inline-block h-3 w-3 rounded-sm", type |> type_colour() |> mana_bg()]}></span>
            <span class="min-w-32">{invention_name(type)}</span>
            <%= case invention_state(type, @game) do %>
              <% :invented -> %>
                <span id={"invention-state-#{type}"} class="font-semibold">
                  invented: {effect_text(Inventions.effect(type, @game.config))}
                </span>
              <% :open -> %>
                <span id={"invention-state-#{type}"} class="tabular-nums">
                  being invented: {invention_progress(type, @game)}
                </span>
              <% :startable -> %>
                <button
                  id={"start-invention-#{type}"}
                  phx-click="start_invention"
                  phx-value-type={type}
                  class="rounded border px-2 py-0.5 hover:bg-base-200"
                >
                  start ({effect_text(Inventions.effect(type, @game.config))})
                </button>
              <% :locked -> %>
                <span id={"invention-state-#{type}"} class="opacity-60">locked</span>
                <.locked type={type} game={@game} />
            <% end %>
          </div>
        </div>
      </section>
      <h2 class="mt-4 mb-2 font-semibold">Write a book</h2>
      <p class="mb-2 text-sm opacity-60">Free; one writer per book.</p>
      <div class="flex flex-wrap gap-2">
        <button
          :for={colour <- Pentagon.colours()}
          id={"start-book-#{colour}"}
          phx-click="start_book"
          phx-value-colour={colour}
          class="inline-flex items-center gap-2 rounded border px-2 py-1 text-sm hover:bg-base-200"
        >
          <span class={["inline-block h-3 w-3 rounded-sm", mana_bg(colour)]}></span>
          write a {colour} book
        </button>
      </div>
    </section>
    """
  end

  attr :type, :atom, required: true
  attr :game, Game, required: true

  # what a locked type still needs: a swatch with the count per colour short of books, and the
  # invention it requires
  defp locked(assigns) do
    assigns = assign(assigns, :missing, missing(assigns.type, assigns.game))

    ~H"""
    <span
      :if={@missing != []}
      id={"locked-#{@type}"}
      class="inline-flex items-center gap-1 text-xs opacity-80"
    >
      <.icon name="hero-lock-closed" class="h-3 w-3" /> needs
      <%= for item <- @missing do %>
        <span
          :if={match?({:book, _, _}, item)}
          id={"locked-#{@type}-#{elem(item, 1)}"}
          class="inline-flex items-center gap-0.5 tabular-nums"
          title={missing_text(item)}
        >
          <span class={["inline-block h-3 w-3 rounded-sm", mana_bg(elem(item, 1))]}></span>×{elem(
            item,
            2
          )}
        </span>
        <span
          :if={match?({:invention, _}, item)}
          id={"locked-#{@type}-invention"}
          title={missing_text(item)}
        >
          {invention_name(elem(item, 1))}
        </span>
      <% end %>
    </span>
    """
  end

  defp missing(type, game),
    do:
      type |> Blueprint.fetch!() |> Requirements.missing(game.books, game.inventions, game.config)

  defp missing_text({:book, colour, 1}), do: "1 more #{colour} book"
  defp missing_text({:book, colour, count}), do: "#{count} more #{colour} books"
  defp missing_text({:invention, type}), do: "#{invention_name(type)} invented"

  defp locked_title(type, game) do
    case missing(type, game) do
      [] -> nil
      missing -> "needs " <> Enum.map_join(missing, " and ", &missing_text/1)
    end
  end

  defp selected_worker(_game, nil), do: nil
  defp selected_worker(game, worker_id), do: Enum.find(game.workers, &(&1.id == worker_id))

  # the selected worker's weekly price on the route, in whole gold; nil without a selection
  defp route_price(route, game, worker_id) do
    with %{} = worker <- selected_worker(game, worker_id),
         do: route |> Place.type() |> Trades.price(worker, game.config) |> units()
  end

  # the trade routes and the hunting camp not open yet: shown locked until their requirements
  # are met and they open
  defp closed_places(game) do
    for %{engine: engine, type: type} = blueprint <- Blueprint.all(),
        engine in [:trade, :expedition],
        not Requirements.open?(game.places, blueprint),
        do: type
  end

  defp unlocked_message([]), do: nil

  defp unlocked_message(types),
    do: Enum.map_join(types, " ", &"The #{route_or_camp_name(&1)} is open: place workers on it.")

  # the name of a trade route (R16) or the hunting camp (R17) by type
  defp route_or_camp_name(:grain_trade), do: "grain trade route"
  defp route_or_camp_name(:hunting), do: "hunting camp"

  defp haul_message(nil), do: nil

  defp haul_message(%{hunters: hunters, luck: luck, food: food, suspicion_change: change}),
    do:
      "#{hunters} hunter(s) brought a haul of #{units(food)} food (#{luck} luck); " <>
        "the king's suspicion #{signed_count(change)}."

  # the last report with a haul, newest first in `reports`
  defp last_haul(reports), do: Enum.find(reports, & &1.haul)

  defp signed_count(change) when change > 0, do: "+#{change}"
  defp signed_count(change), do: "#{change}"

  defp invention_state(type, game),
    do: Inventions.state(type, game.places, game.inventions, game.books, game.config)

  # the invented types in catalogue order
  defp invented(game), do: Enum.filter(Inventions.types(), &(&1 in game.inventions))

  defp invention_name(:plough), do: "improved plough I"
  defp invention_name(:plough_2), do: "improved plough II"

  defp short_name(:plough), do: "plough I"
  defp short_name(:plough_2), do: "plough II"

  defp effect_text({:farm_output, bonus}), do: "farm output +#{percent(bonus)}"

  # an open invention's progress and workers
  defp invention_progress(type, game) do
    project = Inventions.project(game.places, type)
    workers = game.workers |> Place.workers_at(project.id) |> length()

    "#{units(project.progress)}/#{units(project.target)} knowledge, " <>
      "#{workers}/#{Inventions.capacity(type, game.config)} workers"
  end

  # the farm's total bonus from inventions, e.g. "+25% (plough I + II)"; nil without one
  defp farm_bonus(game) do
    case Inventions.farm_inventions(game.inventions, game.config) do
      [] ->
        nil

      types ->
        # "plough I + plough II" reads as "plough I + II"
        names =
          types
          |> Enum.map_join(" + ", &short_name/1)
          |> String.replace(" + plough ", " + ")

        "+#{percent(Inventions.farm_bonus(game.inventions, game.config))} (#{names})"
    end
  end

  # per mille as a percentage, with one decimal when needed: 125 -> "12.5%", 250 -> "25%"
  defp percent(permille) when rem(permille, 10) == 0, do: "#{div(permille, 10)}%"
  defp percent(permille), do: "#{div(permille, 10)}.#{rem(permille, 10)}%"

  attr :worker, :map, required: true
  attr :selected, :boolean, default: false

  defp worker(assigns) do
    ~H"""
    <span class="inline-flex items-center gap-0.5">
      <button
        id={"worker-#{@worker.id}"}
        phx-click="select_worker"
        phx-value-id={@worker.id}
        class={[
          "inline-block h-5 w-5 rounded-sm transition hover:scale-110",
          mana_bg(@worker.colour),
          @worker.trained && "ring-2 ring-neutral",
          @worker.travel > 0 && "opacity-40",
          @selected && "outline-3 outline-offset-2 outline-neutral"
        ]}
        title={worker_title(@worker)}
      ></button>
      <span
        :if={@worker.travel > 0}
        id={"travel-#{@worker.id}"}
        class="text-xs tabular-nums opacity-60"
        title="weeks of travel left"
      >
        ↦{@worker.travel}
      </span>
    </span>
    """
  end

  defp worker_title(worker) do
    [
      to_string(worker.colour),
      worker.trained && "trained",
      worker.travel > 0 && "travelling #{worker.travel} more week(s)"
    ]
    |> Enum.filter(& &1)
    |> Enum.join(", ")
  end

  defp site?(place), do: match?(%Project{gives: {:building, _}}, place)
  defp demand_project?(place), do: match?(%Project{gives: {:demand, _}}, place)
  defp book?(place), do: match?(%Project{gives: {:book, _}}, place)
  defp farm?(place), do: match?(%Building{blueprint: %{type: :farm}}, place)
  defp invention?(place), do: match?(%Project{gives: {:invention, _}}, place)
  defp trade?(place), do: match?(%Trade{}, place)
  defp expedition?(place), do: match?(%Expedition{}, place)

  # a book shows its own colour, not its blue method
  defp card_colour(%Project{gives: {:book, colour}}), do: colour
  defp card_colour(place), do: Place.colour(place)

  # a site is named after the building it gives, a demand project after its good
  defp place_name(%Project{gives: {:building, type}}), do: type

  defp place_name(%Project{gives: {:demand, _}} = project),
    do: "king's demand: #{Place.good(project)}"

  defp place_name(%Project{gives: {:book, colour}}), do: "#{colour} book"
  defp place_name(%Project{gives: {:invention, type}}), do: invention_name(type)
  defp place_name(%Trade{} = trade), do: trade |> Place.type() |> route_or_camp_name()
  defp place_name(%Expedition{} = camp), do: camp |> Place.type() |> route_or_camp_name()

  defp place_name(place), do: Place.type(place)

  # workers / capacity; a demand project takes any number
  defp workers_label(game, place) do
    count = game.workers |> Place.workers_at(place.id) |> length()

    case Placement.capacity(place, game.config) do
      :unlimited -> "#{count}"
      capacity -> "#{count}/#{capacity}"
    end
  end

  defp type_colour(type), do: Blueprint.fetch!(type).colour

  defp per_mille(share), do: "#{div(share, 10)}.#{rem(share, 10)}%"

  attr :forecast, :map, required: true
  attr :week, :integer, required: true

  defp stock_forecast(assigns) do
    ~H"""
    <span class={["font-semibold", forecast_class(@forecast.direction)]}>
      {direction(@forecast.change)} {signed(@forecast.change)}/week
    </span>
    <span :if={Map.get(@forecast, :weeks_left)} class="font-semibold text-error">
      · runs out {if(@forecast.weeks_left == 0,
        do: "now",
        else: "in week #{@week + @forecast.weeks_left} (#{weeks(@forecast.weeks_left)})"
      )}
    </span>
    """
  end

  defp forecast_class(:rising), do: "text-success"
  defp forecast_class(:falling), do: "text-error"
  defp forecast_class(:steady), do: "opacity-60"

  defp signed(amount) when amount > 0, do: "+" <> units(amount)
  defp signed(amount), do: units(amount)

  defp weeks(1), do: "1 week"
  defp weeks(n), do: "#{n} weeks"

  attr :happiness, :map, default: nil

  defp happiness(assigns) do
    ~H"""
    <p id="happiness" class="mt-2 text-sm tabular-nums">
      <span class="pr-4">happiness</span>
      <%= if @happiness do %>
        <span
          id="happiness-now"
          class={["font-semibold", step_class(@happiness.step)]}
          title="last week's culture production against what every worker needs; changes food and defence production"
        >
          step {signed_step(@happiness.step)}
        </span>
        <span class="opacity-70">
          ratio {per_mille(@happiness.ratio)}<.without_grace happiness={@happiness} />
        </span>
      <% else %>
        <span class="opacity-60">from week 1</span>
      <% end %>
    </p>
    """
  end

  attr :happiness, :map, required: true

  defp without_grace(assigns) do
    ~H"""
    <span :if={@happiness.step != @happiness.step_without_grace}>
      , grace period: would be {signed_step(@happiness.step_without_grace)}
    </span>
    """
  end

  defp signed_step(step) when step > 0, do: "+#{step}"
  defp signed_step(step), do: Integer.to_string(step)

  defp step_class(step) when step > 0, do: "text-success"
  defp step_class(step) when step < 0, do: "text-error"
  defp step_class(_step), do: "opacity-60"

  attr :game, Game, required: true
  attr :report, :map, required: true
  attr :forecast, :map, default: nil

  defp bandits(assigns) do
    assigns =
      assigns
      |> assign(:threshold, Bandits.threshold(assigns.game.config))
      |> assign(:weeks_to_raid, Bandits.weeks_to_raid(assigns.game.bandits, assigns.game.week))

    ~H"""
    <section id="bandits">
      <h2 class="mb-2 font-semibold">Bandits</h2>
      <p id="bandit-threat" class="text-sm tabular-nums">
        Threat {units(@game.bandits.threat)} / {units(@threshold)}
        <span
          :if={is_nil(@weeks_to_raid)}
          id="bandit-threat-direction"
          class={["ml-2 font-semibold", direction_class(@report.bandit_threat_change)]}
          title="change in the last week, from its gold and protected gold"
        >
          {direction(@report.bandit_threat_change)}
        </span>
        <span
          :if={@forecast}
          id="forecast-bandits"
          class={[
            "ml-2",
            if(@forecast.weeks_to_threshold == :never, do: "opacity-60", else: "text-error")
          ]}
          title="at the last week's pressure, if nothing changes"
        >
          {if(@forecast.weeks_to_threshold == :never,
            do: "· threshold: never",
            else:
              "· threshold in week #{@game.week + @forecast.weeks_to_threshold} (#{weeks(@forecast.weeks_to_threshold)})"
          )}
        </span>
      </p>
      <p
        :if={@weeks_to_raid}
        id="bandits-approaching"
        class="mt-1 text-sm font-semibold text-error tabular-nums"
      >
        Bandits are on their way: they raid in week {@game.bandits.raid_week} ({@weeks_to_raid} {if(
          @weeks_to_raid == 1,
          do: "week",
          else: "weeks"
        )} left).
      </p>
    </section>
    """
  end

  defp direction(change) when change > 0, do: "▲ rising"
  defp direction(change) when change < 0, do: "▼ falling"
  defp direction(_change), do: "● steady"

  defp direction_class(change) when change > 0, do: "text-error"
  defp direction_class(change) when change < 0, do: "text-success"
  defp direction_class(_change), do: "opacity-60"

  defp units(amount) do
    if rem(amount, Fixed.scale()) == 0 do
      amount |> div(Fixed.scale()) |> Integer.to_string()
    else
      :erlang.float_to_binary(amount / Fixed.scale(), [:compact, decimals: 3])
    end
  end
end
