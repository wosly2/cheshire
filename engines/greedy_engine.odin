package engines

import "../chess"
import "../uci"

/* === API === */

GREEDY :: uci.Engine {
    init          = board_only_init,
    uci_go        = greedy_go,
    uci_handshake = greedy_handshake,
    uci_position  = board_only_position,
    uci_new_game  = board_only_new_game,
}

BoardOnlyEngineData :: struct {
    board: Undoable_Board,
}

greedy_handshake :: proc(engine_data: rawptr) -> (author, id: string) {
    return "sawyerjackson", "Greedy"
}

board_only_init :: proc() -> rawptr {
    state := new(BoardOnlyEngineData)
    state^ = BoardOnlyEngineData {
        board = Undoable_Board{inner = chess.parse_fen(chess.STARTING_FEN) or_else Board{}},
    }
    return state
}

board_only_new_game :: proc(engine_data: rawptr) {
    engine := cast(^BoardOnlyEngineData)engine_data
    engine.board = Undoable_Board {
        inner = chess.parse_fen(chess.STARTING_FEN) or_else Board{},
    }
}

greedy_go :: proc(engine_data: rawptr, params: uci.GoParams, ctrl: ^uci.SearchControl) -> (best_move: Move, ponder: Move) {
    engine := cast(^BoardOnlyEngineData)engine_data

    if params.perft {
        perft_helper(&engine.board, params.depth.? or_else 1)
        return
    }

    if params.infinite do for !uci.stop_requested(ctrl) {}

    return naive_search(engine.board.inner, params.depth.? or_else 1), NO_MOVE
}

board_only_position :: proc(engine_data: rawptr, starting_pos: Board, moves: []Move) {
    engine := cast(^BoardOnlyEngineData)engine_data

    naive_position_helper(&engine.board.inner, starting_pos, moves)
}
