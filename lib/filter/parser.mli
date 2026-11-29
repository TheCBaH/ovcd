(** Parsing filter patterns from strings.

    Internally uses a Menhir grammar ([Grammar]) and an ocamllex lexer ([Lexer]). Callers only need this module; the
    others are internal. *)

val parse : string -> (Ast.pattern, string) result
(** [parse s] returns [Ok pattern] or [Error msg] without raising. An empty string is always an error. *)

val parse_exn : string -> Ast.pattern
(** Like [parse] but raises [Invalid_argument] on any error. *)
