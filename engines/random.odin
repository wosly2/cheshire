package engines

import "core:fmt"
import "core:math/rand"

import "../chess"
import "../uci"

/* === API === */

RANDOM_ENGINE :: uci.Engine {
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
    return "sawyerjackson", "random"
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

    if params.perft {
        naive_perft(engine.board, params.depth.? or_else 1)
        return
    }

    player_color := chess.color_to_move(engine.board)
    candidates := chess.move_candidates(engine.board, player_color)
    legal := make([dynamic]chess.Move, context.temp_allocator)

    for candidate in candidates {
        move := candidate
        // if chess.pawn_is_promoted(engine.board, move) {
        //     move.promote = .Queen
        // }

        trial := engine.board
        if chess.make_checked(&trial, move) {
            append(&legal, move)
        }
        append(&legal, move)
    }

    if len(legal) == 0 {
        best_move, ponder = chess.NO_MOVE, chess.NO_MOVE
    }

    if params.infinite do for !uci.stop_requested(ctrl) {}

    return rand.choice(legal[:], gen = engine.rng), chess.NO_MOVE
}

random_position :: proc(engine_data: rawptr, starting_pos: chess.Board, moves: []chess.Move) {
    engine := cast(^RandomEngineData)engine_data

    naive_position(&engine.board, starting_pos, moves)
}
