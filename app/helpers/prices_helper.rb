module PricesHelper
  # Render a copper amount as a rounded gold price (silver/copper dropped for clarity).
  # nil renders as a muted dash; sub-1-gold amounts render as "<1g".
  def format_gold(copper, dash: "—")
    return tag.span(dash, class: "text-slate-600") if copper.nil?

    gold = copper.to_i / 10_000.0
    label = copper.to_i.positive? && gold < 1 ? "<1" : number_with_delimiter(gold.round)

    tag.span(
      safe_join([ tag.span(label, class: "text-amber-300"), tag.span("g", class: "text-amber-500/60") ]),
      class: "whitespace-nowrap tabular-nums"
    )
  end
end
