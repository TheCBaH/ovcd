[@@@ai_disclosure "ai-generated"]
[@@@ai_model "claude-opus-5-5"]
[@@@ai_provider "Anthropic"]

(** FST input, and choosing between VCD and FST by content.

    An FST file parses to what {!Ovcd.Vcd.parse_file} makes of the VCD that GTKWave's [fst2vcd -e] writes for it, with
    the same identifier codes, except that reals keep every bit rather than [fst2vcd]'s 16 digits. Value changes are
    decoded one FST block at a time as the simulation sequence is consumed. {!parse_file}, {!open_file} and {!open_at}
    close the file when the sequence ends or a pull raises; {!with_file} and {!File} leave closing to the caller.

    FST times are unsigned 64-bit, but {!Ovcd_types.Timestamp.compare} is signed: a time at or above 2{^ 63} sorts
    before 0 in time ranges and {!Ovcd.Vcd.Stateful}. Such files are not supported.

    Usage:
    {[
      let { Ovcd.Vcd.header; simulation } = Ovcd_fst.open_file "sim.fst" in
      ...
    ]} *)

type format = [ `Vcd | `Fst ]

val detect_string : string -> format
(** [`Fst] when the data starts with an FST header block or a gzip-wrapped FST, [`Vcd] otherwise. *)

val detect_file : string -> format
(** {!detect_string} on the first bytes of a file. Raises {!Ovcd.Vcd.Error.E} with [`Io] if it cannot be read. *)

val parse_string : ?select:(Ovcd_types.ID.t -> bool) -> string -> Ovcd.Vcd.parse_result
(** Parse an FST held in memory. Raises {!Ovcd.Vcd.Error.E}.

    [select] is as in {!Ovcd.Vcd.parse_string}: the first pull calls it once per distinct ID, and the changes of
    unselected IDs are neither decompressed nor made into events. *)

val parse_file : ?select:(Ovcd_types.ID.t -> bool) -> string -> Ovcd.Vcd.parse_result
(** Parse an FST file by path. Raises {!Ovcd.Vcd.Error.E}, with [`Io] if it cannot be opened. *)

val open_string : ?select:(Ovcd_types.ID.t -> bool) -> string -> Ovcd.Vcd.parse_result
(** {!parse_string} or {!Ovcd.Vcd.parse_string}, as {!detect_string} decides. *)

val open_file : ?select:(Ovcd_types.ID.t -> bool) -> string -> Ovcd.Vcd.parse_result
(** {!parse_file} or {!Ovcd.Vcd.parse_file}, as {!detect_file} decides. *)

val with_file : ?select:(Ovcd_types.ID.t -> bool) -> string -> (Ovcd.Vcd.parse_result -> 'a) -> 'a
(** {!Ovcd.Vcd.with_file} for a VCD or an FST, as {!detect_file} decides: the file is closed when [f] returns or raises.
*)

val blocks : string -> (Ovcd_types.Timestamp.t * Ovcd_types.Timestamp.t) array
(** The start and end times of an FST file's value change blocks, read from their headers alone. Raises as {!parse_file}
    does, and {!Ovcd.Vcd.Error.E} with [`Not_fst] for a VCD file. *)

val open_at :
  ?select:(Ovcd_types.ID.t -> bool) ->
  string ->
  time:Ovcd_types.Timestamp.t ->
  Ovcd.Vcd.Stateful.state * Ovcd.Vcd.parse_result
(** [open_at path ~time] starts reading an FST file at a block boundary instead of at the beginning. Raises as
    {!parse_file} does, and {!Ovcd.Vcd.Error.E} with [`Not_fst] for a VCD file.

    The block is the last one that starts at or before [time] (the first if none does), moved back while a timestamp has
    changes both in it and in the block before. The stream therefore starts at a whole timestep, which is {e not} [time]
    in general: it is the start of that block's first timestep, and the caller skips forward.

    The state is the value of each selected ID after all changes before the stream, and the simulation continues from
    there: its events are those of the full stream from that timestep on, except that there is no [$dumpvars] section
    and no frame, and it starts with a [Timestamp]. Pass the state as [~init] to {!Ovcd.Vcd.Stateful.stream}, which then
    yields the full stream's events from that timestep on, [changes] alike and [state] but for the extra IDs below.

    With the first block, the state is empty and the result is that of {!parse_file}: the initial values arrive as the
    stream's [$dumpvars] changes, as usual. The state may otherwise hold IDs that the full stream has not yet assigned,
    at the value the file's frame gives them. *)

(** {2 Result variants}

    Each is the function of the same name with the errors it raises before the simulation starts returned as [Error].
    Errors found while pulling a simulation still raise {!Ovcd.Vcd.Error.E}. *)

val parse_string_result :
  ?select:(Ovcd_types.ID.t -> bool) -> string -> (Ovcd.Vcd.parse_result, Ovcd.Vcd.Error.error) result

val parse_file_result :
  ?select:(Ovcd_types.ID.t -> bool) -> string -> (Ovcd.Vcd.parse_result, Ovcd.Vcd.Error.error) result

val open_string_result :
  ?select:(Ovcd_types.ID.t -> bool) -> string -> (Ovcd.Vcd.parse_result, Ovcd.Vcd.Error.error) result

val open_file_result :
  ?select:(Ovcd_types.ID.t -> bool) -> string -> (Ovcd.Vcd.parse_result, Ovcd.Vcd.Error.error) result

val blocks_result : string -> ((Ovcd_types.Timestamp.t * Ovcd_types.Timestamp.t) array, Ovcd.Vcd.Error.error) result

val open_at_result :
  ?select:(Ovcd_types.ID.t -> bool) ->
  string ->
  time:Ovcd_types.Timestamp.t ->
  (Ovcd.Vcd.Stateful.state * Ovcd.Vcd.parse_result, Ovcd.Vcd.Error.error) result

(** An open FST file, for readers that start several streams on one file (a viewer that seeks).

    The handle caches what is expensive to recompute: the header ovcd builds, the identifier codes, and what the FST
    library keeps on the file. {!parse_file} and {!open_at} open a new file for each call and decode all of that again.

    A handle is single-owner and not thread-safe. A stream {e borrows} the handle: it never closes it, at its end or on
    an error, and the caller calls {!close}. Because the streams of one handle share a file position, a new {!stream} or
    a {!close} invalidates the earlier streams: their next pull raises {!Ovcd.Vcd.Error.E} ([`Superseded] or [`Closed]),
    even if events were already decoded. *)
module File : sig
  type t

  val open_ : string -> (t, Ovcd.Vcd.Error.error) result
  (** Open an FST file; [Error] carries what {!parse_file} would raise, with [`Not_fst] for a VCD file. *)

  val header : t -> Ovcd.Ast.header
  (** The header, built on first use (by this or by {!stream}) and kept. Raises {!Ovcd.Vcd.Error.E} for a damaged
      hierarchy or a closed handle. *)

  val stream :
    ?select:(Ovcd_types.ID.t -> bool) ->
    ?at:Ovcd_types.Timestamp.t ->
    t ->
    Ovcd.Vcd.Stateful.state * Ovcd.Ast.event Seq.t
  (** Start a stream on the handle, invalidating the previous one. Without [at] it is that of {!parse_file}, with an
      empty state; with [at] it is that of {!open_at}, from the block that [time] falls in. The sequence is single-use
      as {!Ovcd.Vcd.parse_result}'s is. Raises {!Ovcd.Vcd.Error.E} as {!parse_file} does. *)

  val blocks : t -> ((Ovcd_types.Timestamp.t * Ovcd_types.Timestamp.t) array, Ovcd.Vcd.Error.error) result
  (** As {!Ovcd_fst.blocks}. *)

  val close : t -> unit
  (** Close the file and invalidate its streams. Idempotent. *)

  val header_builds : t -> int
  (** How many times the header was built from the hierarchy: 1 once {!header} or {!stream} has been called. *)
end

(**/**)

(* Internal, for the tests: the header builder, fed one definition at a time. *)

val collector : unit -> (Fst.Vcd.definition -> unit) * (unit -> Ovcd.Ast.header)
