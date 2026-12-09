package engines

import "../chess"
import "../uci"
import "core:fmt"
import "core:math"
import "core:slice"

naive_position_helper :: proc(board: ^chess.Board, starting_pos: chess.Board, moves: []chess.Move) {
    board^ = starting_pos

    for move in moves {
        chess.make_unchecked(board, move)
    }
}

perft_helper :: proc(board: chess.Board, depth: int, root := true) -> (nodes: int) {
    if depth <= 0 do return 1
    for move in chess.all_moves(board, chess.color_to_move(board)) {
        branch_copy := board; chess.make_unchecked(&branch_copy, move)
        branch_nodes := perft_helper(branch_copy, depth - 1, root = false)
        nodes += branch_nodes
        if root do fmt.printfln("%v: %v", chess.move_to_string(move), branch_nodes)
    }
    if root do fmt.printfln("Nodes searched: %v", nodes)
    return
}


naive_search :: proc(board: chess.Board, depth: int) -> (bestmove: chess.Move) {
    candidates := chess.all_moves(board, chess.color_to_move(board))

    if len(candidates) == 0 do return chess.NO_MOVE

    bestmove = candidates[0]
    best_score := naive_move_eval(board, bestmove)

    for move in candidates[1:] {
        score := naive_move_eval(board, move)
        if score > best_score {
            best_score = score
            bestmove = move
        }
    }
    return
}

naive_move_eval :: proc(board: chess.Board, move: chess.Move) -> (value: f32) {
    trial_board := chess.make_unchecked_copy(board, move)
    if len(chess.all_moves(trial_board, chess.color_to_move(trial_board))) == 0 {
        if chess.king_is_in_check(trial_board, chess.color_to_move(trial_board)) {
            return MATE
        }
        return 0
    }
    return move_capture_value(board, move)
}

EvalMove :: #type proc(board: chess.Board, move: chess.Move) -> f32
StaticEval :: #type proc(board: chess.Board) -> f32

@(private = "file")
EvalMoveData :: struct {
    board: chess.Board,
    eval:  EvalMove,
}

sort_by_eval :: proc(board: chess.Board, moves: []chess.Move, eval: EvalMove) -> []chess.Move {
    eval_data := EvalMoveData {
        board = board,
        eval  = eval,
    }

    slice.sort_by_with_data(moves, proc(i, j: chess.Move, data: rawptr) -> bool {
            data := cast(^EvalMoveData)data
            return data.eval(data.board, i) < data.eval(data.board, j)
        }, &eval_data)

    return {}
}
