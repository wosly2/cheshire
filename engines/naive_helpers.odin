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
