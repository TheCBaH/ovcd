let parse s =
  if String.length s = 0 then Error "empty pattern"
  else
    let lexbuf = Lexing.from_string s in
    match Grammar.pattern Lexer.token lexbuf with
    | p -> Ok p
    | exception Lexer.Lexer_error msg -> Error msg
    | exception Grammar.Error ->
        let col = Lexing.(lexbuf.lex_curr_p.pos_cnum) in
        Error (Printf.sprintf "syntax error at column %d" (col + 1))

let parse_exn s =
  match parse s with
  | Ok p -> p
  | Error msg -> invalid_arg (Printf.sprintf "Ovcd_filter.Parser.parse_exn: %s (input: %S)" msg s)
