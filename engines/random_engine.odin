package engines

import "core:fmt"
import "core:math/rand"

import "../chess"
import "../uci"

/* === API === */

RANDOM :: uci.Engine {
    init          = random_init,
    uci_go        = random_go,
    uci_handshake = random_handshake,
    uci_position  = random_position,
    uci_new_game  = random_new_game,
}

RandomEngineData :: struct {
    rng:   rand.Generator,
    board: chess.Board,
}

random_handshake :: proc(engine_data: rawptr) -> (author, id: string) {
    return "sawyerjackson", "Random"
}

random_init :: proc() -> rawptr {
    state := new(RandomEngineData)
    state^ = RandomEngineData {
        rng   = rand.default_random_generator(),
        board = chess.parse_fen(chess.STARTING_FEN) or_else chess.Board{},
    }
    return state
}

random_new_game :: proc(engine_data: rawptr) {
    engine := cast(^RandomEngineData)engine_data
    engine.board = chess.parse_fen(chess.STARTING_FEN) or_else chess.Board{}
}

random_go :: proc(
    engine_data: rawptr,
    params: uci.GoParams,
    ctrl: ^uci.SearchControl,
) -> (
    best_move: chess.Move,
    ponder: chess.Move,
) {
    engine := cast(^RandomEngineData)engine_data

    undoable := Undoable_Board {
        inner = engine.board,
    }

    if params.perft {
        perft_helper(&undoable, params.depth.? or_else 1)
        return
    }
    candidates := chess.all_moves(engine.board, chess.color_to_move(engine.board))

    if len(candidates) == 0 {
        best_move, ponder = chess.NO_MOVE, chess.NO_MOVE
    }

    if params.infinite do for !uci.stop_requested(ctrl) {}

    return rand.choice(candidates[:][:], gen = engine.rng), chess.NO_MOVE
}

random_position :: proc(engine_data: rawptr, starting_pos: chess.Board, moves: []chess.Move) {
    engine := cast(^RandomEngineData)engine_data

    naive_position_helper(&engine.board, starting_pos, moves)
}
