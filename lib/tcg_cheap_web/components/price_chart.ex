defmodule TcgCheapWeb.PriceChart do
  @moduledoc "The server-rendered chart of a product's or a card's daily prices."

  use TcgCheapWeb, :html

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheapWeb.{Format, Region}

  # Fewer days than this would draw a line or two at the edge of an empty frame.
  @min_chart_days 7

  @doc "The days a chart needs before it draws a line."
  @spec min_days() :: pos_integer()
  def min_days, do: @min_chart_days

  @doc """
  How many days have a price while they are too few for a chart. The first one
  is named only when no day is missing since: "2 days (since 12 November)" in
  late December reads as a mistake.
  """
  @spec few_days_note([Date.t()]) :: String.t()
  def few_days_note(dates) do
    {first, last} = Enum.min_max(dates, Date)
    days = length(dates)

    # Today's price may not be recorded yet.
    if Date.diff(last, first) == days - 1 and Date.diff(Date.utc_today(), last) <= 1,
      do:
        gettext(
          "Mamy ceny z %{days} (od %{date}). Wykres pokażemy, gdy będzie ich co najmniej %{minimum}.",
          days: Format.days(days),
          date: Format.date(first),
          minimum: min_days()
        ),
      else:
        gettext("Mamy ceny z %{days}. Wykres pokażemy, gdy będzie ich co najmniej %{minimum}.",
          days: Format.days(days),
          minimum: min_days()
        )
  end

  @doc """
  A server-rendered chart of daily prices in the region's currency; days
  without a value are gaps. Each series is `%{key, label, class, points:
  [{date, price}]}`.
  """
  attr :id, :string, required: true
  attr :series, :list, required: true
  attr :from, Date, required: true
  attr :to, Date, required: true
  attr :typical, :any, default: nil

  attr :scale, :atom,
    default: :product,
    values: [:product, :magnitude],
    doc:
      "the vertical scale: a product's four-unit floor, or one that shrinks with a cheap card's own amount"

  def price_chart(assigns) do
    assigns = assigns |> assign(:chart, chart(assigns)) |> assign(:min_days, min_days())

    ~H"""
    <figure id={@id} class="price-chart">
      <%= cond do %>
        <% @chart.empty? -> %>
          <p id={"#{@id}-empty"} class="guide-note">
            {gettext("Nie mamy jeszcze historii cen tego produktu.")}
          </p>
        <% @chart.few_days -> %>
          <p id={"#{@id}-few-days"} class="guide-note">
            {few_days_note(@chart.few_days)}
          </p>
        <% true -> %>
          <ul class="price-chart-legend" aria-hidden="true">
            <li :for={line <- @chart.lines} :if={line.points != []} class={"legend-#{line.class}"}>
              {line.label}
            </li>
            <li :if={@chart.typical_y} class="legend-typical">
              {gettext("Zwykle najtaniej")} <strong>{Format.limit_price(@typical)}</strong>
            </li>
          </ul>
          <div class="price-chart-frame">
            <div class="price-chart-scale" aria-hidden="true">
              <span :for={tick <- @chart.y_ticks} style={"--at: #{tick.at}%"}>{tick.label}</span>
            </div>
            <div
              id={"#{@id}-plot"}
              class="price-chart-plot"
              phx-hook=".PriceChartScrub"
              data-days={@chart.days_json}
            >
              <svg
                viewBox={"0 0 #{@chart.width} #{@chart.height}"}
                preserveAspectRatio="none"
                role="img"
                aria-labelledby={"#{@id}-summary"}
              >
                <path
                  :for={area <- @chart.areas}
                  class={["price-chart-area", "price-chart-#{area.class}"]}
                  d={area.d}
                />
                <line
                  :for={tick <- @chart.y_ticks}
                  class="price-chart-grid"
                  x1="0"
                  x2={@chart.width}
                  y1={tick.y}
                  y2={tick.y}
                />
                <line
                  :for={tick <- @chart.x_ticks}
                  :if={tick.grid?}
                  class="price-chart-grid price-chart-grid-month"
                  x1={tick.x}
                  x2={tick.x}
                  y1="0"
                  y2={@chart.height}
                />
                <line
                  :if={@chart.typical_y}
                  class="price-chart-typical"
                  x1="0"
                  x2={@chart.width}
                  y1={@chart.typical_y}
                  y2={@chart.typical_y}
                />
                <%= for line <- @chart.lines do %>
                  <path
                    :for={segment <- line.segments}
                    class={["price-chart-line", "price-chart-#{line.class}"]}
                    d={segment}
                  />
                  <line
                    :for={{x, y} <- line.singles}
                    class={["price-chart-dot", "price-chart-#{line.class}"]}
                    x1={x}
                    x2={x}
                    y1={y}
                    y2={y}
                  />
                <% end %>
                <%= for line <- @chart.lines, line.last do %>
                  <line
                    class="price-chart-end-ring"
                    x1={line.last.x}
                    x2={line.last.x}
                    y1={line.last.y}
                    y2={line.last.y}
                  />
                  <line
                    class={["price-chart-end", "price-chart-#{line.class}"]}
                    x1={line.last.x}
                    x2={line.last.x}
                    y1={line.last.y}
                    y2={line.last.y}
                  />
                <% end %>
              </svg>
              <span
                :for={line <- @chart.lines}
                :if={line.last}
                class={["price-chart-tag", "price-chart-tag-#{line.class}", line.last.side]}
                style={"--x: #{line.last.at_x}%; --y: #{line.last.tag_y}%"}
                aria-hidden="true"
              >
                {line.last.label}
              </span>
              <div
                id={"#{@id}-scrub"}
                class="price-chart-scrub"
                phx-update="ignore"
                aria-hidden="true"
              >
                <span class="price-chart-crosshair"></span>
                <div class="price-chart-tip"></div>
              </div>
            </div>
            <div class="price-chart-axis" aria-hidden="true">
              <span
                :for={tick <- @chart.x_ticks}
                :if={tick.label}
                class={tick.edge}
                style={"--at: #{tick.at}%"}
              >
                {tick.label}
              </span>
            </div>
          </div>
          <figcaption id={"#{@id}-summary"} class="sr-only">
            <span
              :for={line <- @chart.lines}
              :if={line.points != []}
              id={"#{@id}-summary-#{line.key}"}
            >
              {line.label}: {Format.price_range(line.min_price, line.max_price)} ({Format.short_date(
                line.first_date
              )} – {Format.short_date(line.last_date)}).
            </span>
            <span :if={@typical}>{gettext("Linia przerywana: zwykle najtaniej %{price}.",
              price: Format.limit_price(@typical)
            )}</span>
          </figcaption>
      <% end %>
    </figure>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".PriceChartScrub">
      // Pointing at the chart (a finger dragged sideways, or a mouse) shows
      // the nearest day's prices; the server-rendered chart works without it.
      export default {
        mounted() {
          this.scrub = this.el.querySelector(".price-chart-scrub")
          this.tip = this.scrub.querySelector(".price-chart-tip")
          this.cross = this.scrub.querySelector(".price-chart-crosshair")
          this.move = event => this.show(event)
          this.hide = () => this.el.classList.remove("is-scrubbing")
          this.el.addEventListener("pointermove", this.move)
          this.el.addEventListener("pointerdown", this.move)
          this.el.addEventListener("pointerleave", this.hide)
          this.el.addEventListener("pointercancel", this.hide)
        },
        show(event) {
          const days = JSON.parse(this.el.dataset.days)
          if (days.length === 0) return
          const box = this.el.getBoundingClientRect()
          const at = Math.min(Math.max((event.clientX - box.left) / box.width * 100, 0), 100)
          const day = days.reduce((best, d) => Math.abs(d.x - at) < Math.abs(best.x - at) ? d : best)
          this.scrub.querySelectorAll(".price-chart-marker").forEach(m => m.remove())
          this.tip.replaceChildren()
          const date = document.createElement("span")
          date.className = "price-chart-tip-date"
          date.textContent = day.date
          this.tip.append(date)
          for (const value of day.values) {
            const marker = document.createElement("span")
            marker.className = `price-chart-marker price-chart-marker-${value.class}`
            marker.style.setProperty("--x", `${day.x}%`)
            marker.style.setProperty("--y", `${value.y}%`)
            this.scrub.append(marker)
            const price = document.createElement("strong")
            price.className = `price-chart-tip-price price-chart-tip-${value.class}`
            price.textContent = value.price
            this.tip.append(price)
          }
          this.cross.style.setProperty("--x", `${day.x}%`)
          this.el.classList.add("is-scrubbing")
          // Inside the chart, so a sticky header or the screen's edge never
          // hides it, and over none of the day's prices: centred on the day at
          // the top, else at the foot, else between the prices; when none of
          // those is free, beside the crosshair.
          const width = this.tip.offsetWidth, height = this.tip.offsetHeight, gap = 8
          const cross = box.width * day.x / 100
          const ys = day.values.map(v => box.height * v.y / 100)
          const free = top => ys.every(y => y < top - gap || y > top + height + gap)
          const between = (Math.min(...ys) + Math.max(...ys) - height) / 2
          const top = [gap, box.height - height - gap, between].find(free)
          const centred = Math.min(Math.max(cross - width / 2, 0), box.width - width)
          const clear = 12
          const beside = cross + clear + width <= box.width ? cross + clear : Math.max(cross - clear - width, 0)
          this.tip.style.setProperty("--left", `${top === undefined ? beside : centred}px`)
          this.tip.style.setProperty("--top", `${top ?? gap}px`)
        },
        destroyed() {}
      }
    </script>
    """
  end

  @width 600
  @height 200
  # The vertical room, in percent of the chart, that a price tag needs.
  @tag_gap 13.0
  # The room two tags on opposite sides of their points need, gaps included.
  @opposite_tags_gap 32.0

  defp chart(%{series: series, from: from, to: to, typical: typical, scale: scale}) do
    series =
      Enum.map(series, fn line ->
        points =
          for {date, %Decimal{} = price} <- line.points,
              Date.compare(date, from) != :lt and Date.compare(date, to) != :gt,
              do: {date, price}

        Map.put(line, :points, points)
      end)

    points = Enum.flat_map(series, & &1.points)
    all_prices = Enum.map(points, &elem(&1, 1))
    dates = points |> Enum.map(&elem(&1, 0)) |> Enum.uniq()

    cond do
      all_prices == [] ->
        %{empty?: true, few_days: nil}

      length(dates) < @min_chart_days ->
        %{empty?: false, few_days: dates}

      true ->
        # A history shorter than the window starts at its first day, so its
        # line is not squeezed into the right of an empty frame.
        plot(series, all_prices, Enum.min(dates, Date), to, typical, scale)
    end
  end

  defp plot(series, all_prices, from, to, typical, scale) do
    {low, high, step} = price_scale(all_prices ++ List.wrap(typical), scale)
    days = max(Date.diff(to, from), 1)

    x = fn date -> Float.round(Date.diff(date, from) / days * @width, 2) end
    y = fn price -> Float.round((high - to_float(price)) / (high - low) * @height, 2) end

    lines = series |> Enum.map(&line(&1, x, y)) |> place_tags()

    %{
      empty?: false,
      few_days: nil,
      width: @width,
      height: @height,
      y_ticks: y_ticks(low, high, step, y),
      x_ticks: x_ticks(from, to, x),
      typical_y: typical && y.(typical),
      lines: lines,
      areas: areas(lines),
      days_json: days_json(series, x, y)
    }
  end

  # One drawn line gets the tint under it; two would muddy each other.
  defp areas(lines) do
    case Enum.filter(lines, &(&1.points != [])) do
      [line] ->
        for segment <- line.runs, length(segment) > 1 do
          {_date, first_x, _y} = hd(segment)
          {_date, last_x, _y} = List.last(segment)
          "M" <> curve = smooth_path(segment)
          %{class: line.class, d: "M#{first_x},#{@height} L#{curve} L#{last_x},#{@height} Z"}
        end

      _lines ->
        []
    end
  end

  # Every day with a price, for the prices shown under a pointer.
  defp days_json(series, x, y) do
    series
    |> Enum.flat_map(fn line -> Enum.map(line.points, &{elem(&1, 0), line, elem(&1, 1)}) end)
    |> Enum.group_by(&elem(&1, 0))
    |> Enum.sort_by(&elem(&1, 0), Date)
    |> Enum.map(fn {date, values} ->
      %{
        x: percent(x.(date), @width),
        date: Format.date(date),
        values:
          for {_date, line, price} <- values do
            %{y: percent(y.(price), @height), price: Format.limit_price(price), class: line.class}
          end
      }
    end)
    |> Jason.encode!()
  end

  # Each line's end gets its price tag, above its point unless that runs out
  # of the top. Two lines ending at nearly the
  # same price have their tags moved apart (the lower down or, at the foot of
  # the chart, the upper up) and put on one side, so they stay apart.
  defp place_tags(lines) do
    tags =
      lines
      |> Enum.filter(& &1.last)
      |> Enum.sort_by(& &1.last.tag_y)
      |> spread()
      |> Enum.map(&put_in(&1.last[:below?], &1.last.tag_y < 25))
      |> one_side()

    Enum.map(lines, fn line ->
      case Enum.find(tags, &(&1.key == line.key)) do
        nil ->
          line

        %{last: last} ->
          %{line | last: Map.put(last, :side, [side_x(last), last.below? && "is-below"])}
      end
    end)
  end

  defp one_side([upper, lower])
       when lower.last.tag_y - upper.last.tag_y < @opposite_tags_gap and
              upper.last.below? != lower.last.below? do
    below? = lower.last.tag_y < 80
    [put_in(upper.last.below?, below?), put_in(lower.last.below?, below?)]
  end

  defp one_side(tags), do: tags

  defp spread([upper, lower]) when lower.last.tag_y - upper.last.tag_y < @tag_gap do
    lower_y = min(upper.last.tag_y + @tag_gap, 100.0)
    [put_in(upper.last.tag_y, lower_y - @tag_gap), put_in(lower.last.tag_y, lower_y)]
  end

  defp spread(lines), do: lines

  defp side_x(%{at_x: at_x}) when at_x < 50, do: "is-right"
  defp side_x(_last), do: nil

  # A round scale with three to five gridlines that contains every price. A
  # product's range keeps its four-unit floor; a cheaper series, a card at a
  # few groszy or cents, scales with its own amount instead, so its line is
  # not a flat sliver at the foot of the frame.
  defp price_scale(prices, scale) do
    high = prices |> Enum.max(Decimal) |> Decimal.to_float()
    low = prices |> Enum.min(Decimal) |> Decimal.to_float() |> floor_cheap(high, scale)
    span = max(high - low, min_span(high, scale))
    step = nice_step(span / 3) |> tick_step(scale)
    low = max(Float.floor(low / step) * step, 0.0)
    high = Float.ceil(high / step) * step
    high = extend_scale(low, high, step, scale)

    {low, high, step}
  end

  # A card whose dearest price is under a hundred of its currency's smallest
  # coins (a złoty, a euro) is scaled from zero: its trend moving by one cent
  # is a small step, not a jump across the whole chart.
  defp floor_cheap(low, high, :magnitude) do
    if high < 100 * :math.pow(10, -decimals()), do: 0.0, else: low
  end

  defp floor_cheap(low, _high, :product), do: low

  # A card's tick never goes finer than its currency can be paid: a euro card
  # moving between 0,02 and 0,03 gets those two ticks, not invented
  # thousandths. A product's four-unit floor already keeps it coarser.
  defp tick_step(step, :magnitude), do: max(step, :math.pow(10, -decimals()))
  defp tick_step(step, :product), do: step

  # A product's scale keeps its three gridlines; a card's two are enough when
  # its line is one step tall.
  defp extend_scale(low, high, step, :product) do
    if high - low < step * 2, do: low + step * 2, else: high
  end

  defp extend_scale(low, high, step, :magnitude) do
    if high <= low, do: low + step, else: high
  end

  # A product keeps the four-unit floor its chart has always had. A card's
  # history, often a few groszy or cents, never gets more than a quarter of
  # its dearest price as the span, so its line is not a sliver at the foot.
  defp min_span(high, :product) when high > 0, do: max(high * 0.1, 4.0)
  defp min_span(_high, :product), do: 4.0

  defp min_span(high, :magnitude) when high > 0, do: max(high * 0.1, min(4.0, high * 0.25))
  defp min_span(_high, :magnitude), do: 4.0

  defp nice_step(raw) do
    magnitude = :math.pow(10, Float.floor(:math.log10(raw)))
    Enum.find([1, 2, 5, 10], &(&1 * magnitude >= raw)) * magnitude
  end

  defp y_ticks(low, high, step, y) do
    count = round((high - low) / step)

    for index <- 0..count do
      price = Decimal.from_float(low + index * step)
      y_value = y.(price)
      %{y: y_value, at: percent(y_value, @height), label: tick_label(price, step)}
    end
  end

  # Whole units for a product's scale; a scale below one unit writes the
  # currency's own fraction, so a cent never turns into an invented thousandth.
  defp tick_label(price, step) when step < 1, do: Format.chart_price(price, decimals())
  defp tick_label(price, _step), do: Format.whole_price(price)

  defp decimals, do: Region.current().market.decimals

  # The window's first and last day are labelled; each month's first day
  # inside it gets a gridline, and its label in the middle third only, so a
  # phone's narrow axis never prints two dates over each other.
  defp x_ticks(from, to, x) do
    days = max(Date.diff(to, from), 1)

    months =
      from
      |> Date.add(1)
      |> Date.range(to)
      |> Enum.filter(&(&1.day == 1))
      |> Enum.map(fn date ->
        labelled? = Date.diff(date, from) / days > 0.33 and Date.diff(to, date) / days > 0.33
        x_tick(date, x, true, labelled?)
      end)

    [x_tick(from, x, false, true) | months] ++ [x_tick(to, x, false, true)]
  end

  defp x_tick(date, x, grid?, label?) do
    x_value = x.(date)
    at = percent(x_value, @width)

    %{
      x: x_value,
      at: at,
      grid?: grid?,
      label: if(label?, do: Format.short_date(date)),
      edge: edge_class(at)
    }
  end

  # Labels near either end are aligned inwards so they never stick out of the chart.
  defp edge_class(at) when at < 8, do: "edge-start"
  defp edge_class(at) when at > 92, do: "edge-end"
  defp edge_class(_at), do: nil

  defp percent(value, total), do: Float.round(value / total * 100, 2)

  defp to_float(%Decimal{} = price), do: Decimal.to_float(price)

  defp line(%{points: []} = line, _x, _y),
    do: Map.merge(line, %{runs: [], segments: [], singles: [], last: nil})

  defp line(%{points: points} = line, x, y) do
    runs =
      points
      |> Enum.map(fn {date, price} -> {date, x.(date), y.(price)} end)
      |> runs(max_gap(line))

    prices = Enum.map(points, &elem(&1, 1))

    Map.merge(line, %{
      min_price: Enum.min(prices, Decimal),
      max_price: Enum.max(prices, Decimal),
      first_date: points |> List.first() |> elem(0),
      last_date: points |> List.last() |> elem(0),
      segments:
        for(
          run <- runs,
          length(run) > 1,
          do: smooth_path(run)
        ),
      singles: for([{_d, px, py}] <- runs, do: {px, py}),
      runs: runs,
      last: last(List.last(points), x, y)
    })
  end

  # The latest price, marked at the line's end with its amount beside it: above
  # the point unless it is near the top, left of it unless near the left edge.
  defp last({date, price}, x, y) do
    {x_value, y_value} = {x.(date), y.(price)}
    {at_x, at_y} = {percent(x_value, @width), percent(y_value, @height)}

    %{
      x: x_value,
      y: y_value,
      at_x: at_x,
      tag_y: at_y,
      label: Format.limit_price(price)
    }
  end

  # The Cardmarket guide comes out every day: a day missing from its history
  # is a day our import still read the previous guide, so its line runs on
  # across up to a week. A day without a shop price had no shop in stock, and
  # that gap stays open.
  defp max_gap(%{class: "cardmarket"}), do: 7
  defp max_gap(_line), do: 1

  # A smooth line through every price of a run: a monotone cubic curve (the
  # one d3's curveMonotoneX draws), which never bends above or below the two
  # prices it joins, so the smoothing invents no peak or dip.
  defp smooth_path(run) do
    points = Enum.map(run, fn {_date, x, y} -> {x, y} end)
    [{x0, y0} | _rest] = points

    curves =
      points
      |> Enum.zip(tangents(points))
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map_join(" ", fn [{{xa, ya}, ma}, {{xb, yb}, mb}] ->
        third = (xb - xa) / 3

        "C#{coordinate(xa + third)},#{coordinate(ya + ma * third)} " <>
          "#{coordinate(xb - third)},#{coordinate(yb - mb * third)} #{xb},#{yb}"
      end)

    "M#{x0},#{y0} #{curves}"
  end

  # Each point's slope: zero at a turn or on a flat stretch, else limited by
  # the slopes on either side (Fritsch–Carlson); the two ends take their
  # segment's own slope.
  defp tangents(points) do
    pairs = Enum.chunk_every(points, 2, 1, :discard)
    slopes = Enum.map(pairs, fn [{xa, ya}, {xb, yb}] -> (yb - ya) / (xb - xa) end)
    widths = Enum.map(pairs, fn [{xa, _ya}, {xb, _yb}] -> xb - xa end)

    inner =
      [slopes, tl(slopes), widths, tl(widths)]
      |> Enum.zip()
      |> Enum.map(fn {before, next, h_before, h_next} ->
        if before * next <= 0 do
          0.0
        else
          blend = (before * h_next + next * h_before) / (h_before + h_next)
          2 * sign(before) * Enum.min([abs(before), abs(next), abs(blend) / 2])
        end
      end)

    [hd(slopes)] ++ inner ++ [List.last(slopes)]
  end

  defp sign(value) when value < 0, do: -1
  defp sign(_value), do: 1

  defp coordinate(value), do: Float.round(value, 2)

  # Splits points into runs whose days are at most `max_gap` apart; a longer
  # stretch without a price is a gap in the line.
  defp runs(coordinates, max_gap) do
    coordinates
    |> Enum.chunk_while(
      [],
      fn
        point, [] ->
          {:cont, [point]}

        {date, _, _} = point, [{previous, _, _} | _] = run ->
          if Date.diff(date, previous) <= max_gap,
            do: {:cont, [point | run]},
            else: {:cont, Enum.reverse(run), [point]}
      end,
      fn
        [] -> {:cont, []}
        run -> {:cont, Enum.reverse(run), []}
      end
    )
  end
end
