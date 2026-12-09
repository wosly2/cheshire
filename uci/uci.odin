package uci

import "core:bufio"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strconv"
import "core:strings"

import "../chess"

run_engine :: proc(engine: Engine) {
    fmt.println("_|_|_|   _|    _|   _|_|_|_|     _|_|_|   _|    _|   _|_|_|   _|_|_|     _|_|_|_|")
    fmt.println("_|       _|    _|   _|         _|         _|    _|     _|     _|    _|   _|      ")
    fmt.println("_|       _|_|_|_|   _|_|_|       _|_|     _|_|_|_|     _|     _|_|_|     _|_|_|  ")
    fmt.println("_|       _|    _|   _|               _|   _|    _|     _|     _|    _|   _|      ")
    fmt.println("_|_|_|   _|    _|   _|_|_|_|   _|_|_|     _|    _|   _|_|_|   _|    _|   _|_|_|_|")
    fmt.println("Cheshire by Sawyer Jackson")
    fmt.println("Begin UCI commands")


    // make a mutable copy
    engine := engine
    init(&engine)

    scanner: bufio.Scanner
    stdin := os.to_stream(os.stdin)
    bufio.scanner_init(&scanner, stdin, context.temp_allocator)

    search := new(SearchState)

    for {
        if !bufio.scanner_scan(&scanner) do break

        quit := parse_uci(&engine, bufio.scanner_text(&scanner), search)
        if quit do break
    }

    if err := bufio.scanner_error(&scanner); err != nil {
        fmt.eprintln("error scanning input: %v", err)
    }

    fmt.println("bye")

    free_all(context.temp_allocator)
}

warn_ignore :: proc(command, reason: string) {
    fmt.printfln("info string ignoring command: '%v' (%v)", command, reason)
}

parse_uci :: proc(engine: ^Engine, command: string, search: ^SearchState) -> (quit: bool) {
    tokens := strings.split(command, " ", context.temp_allocator)[:]

    if len(tokens) == 0 do return

    switch tokens[0] {

    case "uci": fmt.printfln("id author %v\nid name Cheshire %v\nuciok", uci_handshake(engine))
    case "isready": fmt.println("readyok")
    case "ucinewgame": uci_new_game(engine)
    case "position": parse_position(engine, tokens, command)
    case "go": parse_go(engine, tokens, search)
    case "stop": stop_search(search)
    case "quit": if true {clean_up(engine); return true}     // odd syntax lets sit on own line
    case: warn_ignore(command, "unknown")
    }

    return
}

parse_position :: proc(engine: ^Engine, tokens: []string, command: string) {
    board: chess.Board
    rest: []string

    tokens := tokens[1:]

    if len(tokens) == 0 {
        warn_ignore(command, "no arguments")
        return
    }

    for token in tokens do switch token {
    case "startpos":
        board = chess.parse_fen(chess.STARTING_FEN) or_else panic("bad starting fen")
        rest = tokens[1:]
    case "kiwipete":
        board = chess.parse_fen(chess.KIWIPETE_FEN) or_else panic("bad kiwipete fen")
        rest = tokens[1:]
    case "fen":
        end := len(tokens)
        for t, i in tokens[1:] {
            if t == "moves" {
                end = i + 1 // idx in tokens as the outer slice starts at 1
                break
            }
        }
        ok: bool
        board, ok = chess.parse_fen(strings.join(tokens[1:end], " ", context.temp_allocator))
        if !ok {
            warn_ignore(command, "malformed fen")
            return
        }
        rest = tokens[end:]
    }

    moves := make([dynamic]chess.Move, context.temp_allocator)
    if len(rest) > 0 && rest[0] == "moves" {
        for t in rest[1:] {
            move, ok := chess.parse_move(t)
            if !ok {
                warn_ignore(command, "malformed moves")
                return
            }
            append(&moves, move)
        }
    }

    uci_position(engine, board, moves[:])
}

parse_go :: proc(engine: ^Engine, tokens: []string, search: ^SearchState) {
    params := GoParams{}

    for token, i in tokens {
        next_int: int; next_ok: bool
        if s, ok := slice.get(tokens, i + 1); ok {
            next_int, next_ok = strconv.parse_int(s, 10)
        }
        switch token {
        case "wtime": if next_ok do params.wtime = next_int
        case "btime": if next_ok do params.btime = next_int
        case "winc": if next_ok do params.winc = next_int
        case "binc": if next_ok do params.binc = next_int
        case "movetime": if next_ok do params.movetime = next_int
        case "depth": if next_ok do params.depth = next_int
        case "infinite": params.infinite = true
        case "perft": if next_ok do params.depth, params.perft = next_int, true
        }
    }

    start_search(engine, params, search)
}
