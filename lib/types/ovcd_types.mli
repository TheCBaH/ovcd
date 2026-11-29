module ID : sig
  type t

  val equal : t -> t -> bool
  val compare : t -> t -> int
  val to_string : t -> string
  val of_string : string -> t
  val pp : Format.formatter -> t -> unit
end

module Timestamp : sig
  type t

  val equal : t -> t -> bool
  val of_string : string -> t
  val of_int64 : int64 -> t
  val to_int64 : t -> int64
  val compare : t -> t -> int
  val pp : Format.formatter -> t -> unit
end

module Reference : sig
  type t

  val empty : t
  val push : string -> t -> t
  val equal : t -> t -> bool
  val compare : t -> t -> int

  val make : string list -> string -> t
  (** [make scopes name] is [of_list (scopes @ [name])]: the name is the innermost component. *)

  val to_list : t -> string list
  (** Returns components in outermost-to-innermost (display) order. *)

  val of_list : string list -> t
  (** Build a reference from components in outermost-to-innermost (display) order. Inverse of {!to_list}. *)

  val to_string : t -> string
  val of_string : string -> t
end

module Value : sig
  (** IEEE 1164 9-state logic value. [B0] = drive-0, [B1] = drive-1, [X] = unknown, [Z] = high-impedance, [U] =
      uninitialised, [W] = weak unknown, [L] = weak 0, [H] = weak 1, [Dont_care] = ['-']. Characters are accepted in
      either case and printed in lower case. *)
  type logic = B0 | B1 | X | Z | U | W | L | H | Dont_care

  val char_of_logic : logic -> char
  val pp_logic : Format.formatter -> logic -> unit

  exception InvalidLogicChar of char

  val char_to_logic_exn : char -> logic

  val int_bits : int
  (** Vectors of at most this many digits (= 24) are always [Int] when all digits are 0/1. *)

  (** Decoded value for a bus/vector signal. *)
  type t =
    | Scalar of logic  (** Single-bit value. *)
    | Int of int
        (** All-0/1 vector whose value fits a non-negative native [int]. Vectors of up to {!int_bits} digits are always
            [Int]; a wider vector is [Int] when its value is small enough, so the constructor depends on the value and
            the platform, not on the width. The bit width is in {!Ovcd.Ast.var_decl.size}. *)
    | Int64 of int64
        (** All-0/1 vector of at most 64 digits whose value does not fit [Int]. The payload is the unsigned bit pattern,
            so it is negative when the top bit is set. The bit width is in {!Ovcd.Ast.var_decl.size}. *)
    | Bytes of bytes  (** All-0/1 vector wider than 64 bits, as a big-endian number (leading pad bits zero). *)
    | Scalars of logic list  (** Vector containing at least one bit other than [B0] and [B1]. *)
    | Other of string  (** Unrecognised value, e.g. a ['?'] bit (raw text kept verbatim). *)
    | Real of float  (** Floating-point real value (from [r…] VCD records). *)
    | Port of string  (** Port value from a [p<value> <id>] record, as GTKWave's fst2vcd writes it, kept verbatim. *)
    | String of string  (** String value from an [s…] record, escapes kept as written. *)

  val to_string : t -> string
  (** The value in VCD form. [Int] and [Int64] print without leading zeros, but [Bytes] prints every bit of its bytes,
      so a 65-bit vector prints 72 digits: the printers do not know the declared width. *)

  val to_string_hex : int -> t -> string
  (** Like [to_string] but prints multi-bit numeric values ([Int], [Int64], [Bytes]) in hexadecimal with [h] prefix,
      zero-padded to the width implied by [size]. [Bytes] print at their byte length whatever [size] is. Other values
      print as with [to_string]. Pass the signal's declared bit-width as [size]. *)

  val pp : Format.formatter -> t -> unit
  val zero : t
  val one : t
  val default : t

  val int : int -> t
  (** [int n] constructs an [Int n] value; raises [Invalid_argument] for negative [n]. *)

  val int64 : int64 -> t
  (** [int64 n] returns [Int (Int64.to_int n)] when [n] fits in a native [int], otherwise [Int64 n]. *)

  val bytes : bytes -> t

  val get_int_exn : t -> int
  (** [get_int_exn v] returns the full integer value of [v]. Raises [Invalid_argument] if [v] has bits other than 0/1,
      is wider than a native [int], is a [Real], or is an [Other], [Port] or [String] value. *)

  val get_bool_exn : t -> bool
  (** [get_bool_exn v] returns [false] if [v] is zero, [true] otherwise. Raises [Invalid_argument] under the same
      conditions as {!get_int_exn}. *)

  val get_int : ?default:int -> t -> int
  (** [get_int v] returns the integer value of [v], or [default] (default [0]) if {!get_int_exn} would raise. *)

  val get_bool : ?default:bool -> t -> bool
  (** [get_bool v] returns the boolean value of [v], or [default] (default [false]) if {!get_bool_exn} would raise. *)

  val get_int64_exn : t -> int64
  (** [get_int64_exn v] returns the full [int64] value of [v]. Raises [Invalid_argument] if [v] has bits other than 0/1,
      is wider than 64 bits ([Bytes]), is a [Real], or is an [Other], [Port] or [String] value. *)

  val get_int64 : ?default:int64 -> t -> int64
  (** [get_int64 v] returns the [int64] value of [v], or [default] (default [0L]) if {!get_int64_exn} would raise. *)

  val get_byte_exn : t -> int -> int
  (** [get_byte_exn v byte_idx] returns the byte covering bits [byte_idx*8+7 : byte_idx*8] (LSB = bit 0) as an integer
      in 0..255. Returns 0 for [byte_idx] beyond the payload width (zero-fill). Raises [Invalid_argument] for non-0/1
      bits, [Real], [Other], [Port] or [String] values, and for negative [byte_idx]. *)

  val get_byte : ?default:int -> t -> int -> int
  (** [get_byte v byte_idx] returns the byte value, or [default] (default [0]) if {!get_byte_exn} would raise. *)

  val get_bits_exn : t -> lo:int -> hi:int -> int
  (** [get_bits_exn v ~lo ~hi] extracts bits [[hi:lo]] (LSB = bit 0, inclusive) as an unsigned [int]. Bits beyond the
      payload width are zero-filled. Raises [Invalid_argument] if the range is invalid, wider than [int_bits] bits, or
      the value has bits other than 0/1, is a [Real], or is an [Other], [Port] or [String] value. *)

  val get_bits : ?default:int -> t -> lo:int -> hi:int -> int
  (** [get_bits v ~lo ~hi] extracts bits [[hi:lo]] as an unsigned [int], or [default] (default [0]) if {!get_bits_exn}
      would raise. *)

  val get_bits64_exn : t -> lo:int -> hi:int -> int64
  (** [get_bits64_exn v ~lo ~hi] extracts bits [[hi:lo]] (LSB = bit 0, inclusive) as an unsigned [int64]. Bits beyond
      the payload width are zero-filled. Raises [Invalid_argument] if the range is invalid, wider than 64 bits, or the
      value has bits other than 0/1, is a [Real], or is an [Other], [Port] or [String] value. *)

  val get_bits64 : ?default:int64 -> t -> lo:int -> hi:int -> int64
  (** [get_bits64 v ~lo ~hi] extracts bits [[hi:lo]] as an unsigned [int64], or [default] (default [0L]) if
      {!get_bits64_exn} would raise. *)
end

module Packed : sig
  (** A vector {!Value.t} as two little-endian bit masks. This is a lossy view: X, Z, U, W, L and [Dont_care] all become
      the same unknown bit, so keep the {!Value.t} when the distinction matters. *)

  type t = {
    bits : bytes;  (** Bit [k] is bit [k land 7] of byte [k lsr 3]; [(width + 7) / 8] bytes. *)
    unknown : bytes;
        (** Same layout. A bit is set where the digit is not [B0] or [B1]; [bits] then holds its weak value: set for
            [H], clear for the others. *)
  }

  type error =
    | Not_a_vector of Value.t  (** [Real], [Other], [Port] or [String]. *)
    | Too_wide of { width : int; bytes : int }  (** A [Bytes] value with a bit set at or above [width]. *)

  val of_value : width:int -> Value.t -> (t, error) result
  (** The value as a [width]-bit vector, following VCD's extension rules: a shorter vector is extended with [B0], or
      with [X] or [Z] when its leftmost digit is [X] or [Z]; a longer [Scalars] vector is cut to [width]. [Int] and
      [Int64] are taken modulo [2^width], as a 64-bit pattern. *)
end

[@@@ai_disclosure "ai-assisted"]
[@@@ai_model "claude-sonnet-4-6"]
[@@@ai_provider "Anthropic"]
