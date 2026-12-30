package engines

import "core:fmt"

import "../chess"
import "../uci"

/* === API === */

ALPHABETA :: uci.Engine {
    init          = board_only_init,
    uci_go        = alphabeta_go,
    uci_handshake = alphabeta_handshake,
    uci_position  = board_only_position,
    uci_new_game  = board_only_new_game,
}

alphabeta_handshake :: proc(engine_data: rawptr) -> (author, id: string) {
    return "sawyerjackson", "Alphabeta"
}


alphabeta_go :: proc(
    engine_data: rawptr,
    params: uci.GoParams,
    ctrl: ^uci.SearchControl,
) -> (
    best_move: chess.Move,
    ponder: chess.Move,
) {
    ub := Undoable_Board {
        inner = chess.parse_fen(chess.KIWIPETE_FEN) or_else panic("a!"),
    }
    domake(&ub, chess.parse_move("a1b1") or_else panic("aa!"))
    domake(&ub, chess.parse_move("a6b5") or_else panic("aaa!"))
    domake(&ub, chess.parse_move("a2a3") or_else panic("aaaa!"))

    fresh := chess.parse_fen("r3k2r/p1ppqpb1/1n2pnp1/1b1PN3/1p2P3/P1N2Q1p/1PPBBPPP/1R2K2R b Kkq - 0 2") or_else panic("aaaaa!")

    // fmt.println("equal:", ub.inner == fresh)
    // fmt.printf("replayed: %#v\n", ub.inner)
    // fmt.printf("fresh:    %#v\n", fresh)

    engine := cast(^BoardOnlyEngineData)engine_data

    if params.perft {
        perft_helper(&engine.board, params.depth.? or_else 1)
        return
    }

    depth := params.depth.? or_else 5
    if params.infinite do depth = 99999

    alpah_beta_data := AlphaBetaData{-MATE, MATE, true}
    best_move = iterative_search(engine.board.inner, depth, alphabeta, simple_eval_board, ctrl, search_data = &alpah_beta_data)

    return
}
