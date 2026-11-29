[@@@ai_disclosure "ai-assisted"]
[@@@ai_model "claude-sonnet-4-6"]
[@@@ai_provider "Anthropic"]

module ID_set = Ovcd.Vcd.ID_set
(** Signal ID set; alias of [Ovcd.Vcd.ID_set] so types unify when passing filter sets to [Stateful.stream]. *)

type filter
(** Maps each matched [ID.t] to the specific subset of its [Reference.t] aliases that were selected by the user's
    patterns. Keeping per-alias granularity avoids printing unselected aliases of a matched ID. *)

type unmatched = { patterns : string list; regexes : string list }
(** The source text of the patterns and regexes that matched no signal, in the order given. *)

val build_filter :
  Ovcd.Vcd.Resolver.t -> (string * Ovcd_filter.Ast.pattern) list -> (string * Re.re) list -> filter option * unmatched
(** Build a filter from DSL patterns and compiled PCRE regexes, one {!Ovcd.Vcd.Resolver.find_all} per pattern. The
    filter is [None] when both lists are empty (meaning "all signals"). Nothing is printed: the caller reports the
    unmatched patterns and regexes. *)

val filter_ids : filter -> ID_set.t
(** Extract the set of matched IDs, for use with [Stateful.stream ~reported] or [Stateful.stream ~tracked]. *)

val mem_filter : filter option -> Ovcd_types.ID.t -> bool
(** [true] when [filter = None] (all signals pass) or the ID is present in the filter. *)

val selected_refs : Ovcd.Vcd.Resolver.t -> filter option -> Ovcd_types.ID.t -> Ovcd.Vcd.Ref_set.t
(** The references to print for [id] given [filter]. [None] → all references from the resolver. [Some f] → only the
    subset of references that were explicitly selected for this ID. *)

val build_strip_map : Ovcd.Vcd.Resolver.t -> filter option -> (Ovcd_types.Reference.t -> Ovcd_types.Reference.t) option
(** Build a function that strips the longest common scope prefix from the selected signal references. Returns [None]
    when the prefix is empty (nothing to strip). [filter = None] means all signals contribute to the prefix computation.
    References not in the selected set are returned unchanged by the returned function. *)

val parse_range : string -> Ovcd.Vcd.time_range
(** Parse a single time-range specification string into a {!Ovcd.Vcd.time_range}.

    Syntax:
    - ["...N"] or ["..N"] or ["-N"] — from the start to [N] (inclusive)
    - ["N-..."] or ["N-.."] or ["N-"] — from [N] to the end
    - ["N-M"] or ["N:M"] — from [N] to [M] (both inclusive)
    - ["N:"] / [":M"] — open lower / upper bound (colon form only)
    - ["N"] — point range [[N, N]]
    - ["..."] or [".."] — all time

    Bounds are decimal digits only. Raises [Failure] with a readable message for an empty spec, a bound that is not a
    decimal number, and a start after the stop. *)

val in_ranges : Ovcd.Vcd.time_range list -> Ovcd_types.Timestamp.t -> bool
(** [in_ranges ranges t] is [true] when [t] falls inside at least one range, or when [ranges] is empty (all time). *)

val past_all_ranges : Ovcd.Vcd.time_range list -> Ovcd_types.Timestamp.t -> bool
(** [past_all_ranges ranges t] is [true] when [t] is strictly past every range's [stop]. Early-exit guard. Always
    [false] when [ranges] is empty or any range has no [stop]. *)

val error_message : Ovcd.Vcd.Error.error -> string
(** The line the tools print for an error: the system message for [`Io], ["parse error: "] and
    {!Ovcd.Vcd.Error.pp_error} otherwise. *)
