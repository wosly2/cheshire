package engines

import "../chess"
import "../uci"
import "core:math"

simple_eval_board :: proc(board: chess.Board) -> f32 {
    sign: f32 = -1 if chess.color_to_move(board) == .Black else 1
    diff := board_pawn_value(board, .White) - board_pawn_value(board, .Black)
    return diff * sign
}

SearchEval :: #type proc(
    board: chess.Board,
    depth: int,
    s: ^SearchEvalState,
    static_eval: StaticEval,
    data: rawptr,
) -> (
    max_eval: f32,
)

iterative_search :: proc(
    board: chess.Board,
    max_depth: int,
    search_eval: SearchEval,
    static_eval: StaticEval,
    ctrl: ^uci.SearchControl,
    search_data: rawptr = {},
    check_interval_power: f32 = 12,
) -> (
    bestmove: chess.Move,
) {
    state := SearchEvalState {
        ctrl           = ctrl,
        nodes          = 1,
        check_interval = int(math.round(math.pow(2, check_interval_power))),
    }

    all_moves := chess.all_moves(board, chess.color_to_move(board))

    for depth in 1 ..= max_depth {
        best_score := -MATE
        iter_best := chess.NO_MOVE

        for move in all_moves {
            score := -search_eval(chess.make_unchecked_copy(board, move), depth - 1, &state, static_eval, search_data)

            if score > best_score {
                best_score = score
                bestmove = move
            }
        }

        if state.stopped do break
        if iter_best != chess.NO_MOVE do bestmove = iter_best
    }

    return
}

SearchEvalState :: struct {
    ctrl:           ^uci.SearchControl,
    nodes:          int,
    stopped:        bool,
    check_interval: int,
}

AlphaBetaData :: struct {
    alpha, beta:       f32,
    maximizing_player: bool,
}

alphabeta :: proc(board: chess.Board, depth: int, s: ^SearchEvalState, eval: StaticEval, ab: rawptr) -> (value: f32) {
    assert(ab != nil)
    ab := cast(^AlphaBetaData)ab

    if depth == 0 do return eval(board)

    s.nodes += 1
    if s.nodes & (s.check_interval - 1) == 0 do if uci.stop_requested(s.ctrl) do s.stopped = true
    if s.stopped do return 0

    all_moves := chess.all_moves(board, chess.color_to_move(board))

    // we already catch mates later but this check lets us just see that
    // a stalemate is 0 eval, which i think is true
    if len(all_moves) == 0 do if chess.king_is_in_check(board, chess.color_to_move(board)) {
        return -MATE if ab.maximizing_player else MATE
    } else {
        return 0
    }

    if ab.maximizing_player {
        value = -MATE
        for move in all_moves {
            node_ab := AlphaBetaData{ab.alpha, ab.beta, false}
            value = max(value, alphabeta(chess.make_unchecked_copy(board, move), depth - 1, s, eval, &node_ab))

            if s.stopped do return 0

            if value >= ab.beta do break // β cuttoff
            ab.alpha = max(ab.alpha, value)
        }
        return
    } else {
        value = MATE
        for move in all_moves {
            node_ab := AlphaBetaData{ab.alpha, ab.beta, true}
            value = min(value, alphabeta(chess.make_unchecked_copy(board, move), depth - 1, s, eval, &node_ab))

            if s.stopped do return 0

            if value <= ab.alpha do break // α cuttoff
            ab.beta = min(ab.beta, value)
        }
        return
    }
}

negamax :: proc(board: chess.Board, depth: int, s: ^SearchEvalState, eval: StaticEval, _: rawptr = {}) -> (max_eval: f32) {
    s.nodes += 1
    if s.nodes & (s.check_interval - 1) == 0 do if uci.stop_requested(s.ctrl) do s.stopped = true
    if s.stopped do return 0

    if depth == 0 do return eval(board)
    max_eval = -MATE

    all_moves := chess.all_moves(board, chess.color_to_move(board))
    if len(all_moves) == 0 && !chess.king_is_in_check(board, chess.color_to_move(board)) do max_eval = 0

    for move in all_moves {
        score := -negamax(chess.make_unchecked_copy(board, move), depth - 1, s, eval)
        // throw out half-baked result.
        // we do this because even if this current board
        // might have great eval, the next could be a horrible blunder
        if s.stopped do return 0
        if score > max_eval do max_eval = score
    }

    return
}

// ideas for next: implement a quiescence search to eliminate horizon blunders
