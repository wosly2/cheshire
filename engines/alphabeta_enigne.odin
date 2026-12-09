package engines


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
    engine := cast(^BoardOnlyEngineData)engine_data

    if params.perft {
        perft_helper(engine.board, params.depth.? or_else 1)
        return
    }

    depth := params.depth.? or_else 5
    if params.infinite do depth = 99999

    alpah_beta_data := AlphaBetaData{-MATE, MATE, true}
    best_move = iterative_search(engine.board, depth, alphabeta, simple_eval_board, ctrl, search_data = &alpah_beta_data)

    return
}
