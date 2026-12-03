package engines

import "../chess"
import "../uci"
import "core:fmt"

naive_position :: proc(board: ^chess.Board, starting_pos: chess.Board, moves: []chess.Move) {
    board^ = starting_pos

    for move in moves {
        chess.make_unchecked(board, move)
    }
}

naive_perft :: proc(board: chess.Board, depth: int, root := true) -> (nodes: int) {
    if depth <= 0 do return 1
    for move in chess.move_candidates(board, chess.color_to_move(board)) {
        branch_copy := board; chess.make_unchecked(&branch_copy, move)
        branch_nodes := naive_perft(branch_copy, depth - 1, root = false)
        nodes += branch_nodes
        if root do fmt.printfln("%v: %v", chess.move_to_string(move), branch_nodes)
    }
    if root do fmt.printfln("Nodes searched: %v", nodes)
    return
}
