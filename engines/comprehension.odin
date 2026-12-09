package engines

import "../chess"

MATE: f32 : 100_000

// note: 1.0 == 100 centipawn
piece_value :: proc(p: chess.PieceType) -> f32 {
    switch p {
    case .King: return 0
    case .None: return 0
    case .Pawn: return 1
    case .Knight: return 3
    case .Bishop: return 3
    case .Rook: return 5
    case .Queen: return 9
    }

    return 0
}

move_checks :: proc(board: chess.Board, move: chess.Move) -> bool {
    return chess.king_is_in_check(chess.make_unchecked_copy(board, move), chess.opposite(board.pieces[move.from].color))
}

move_capture_value :: proc(board: chess.Board, move: chess.Move) -> (value: f32) {
    return piece_value(board.pieces[move.to].type)
}

board_pawn_value :: proc(board: chess.Board, color: chess.Color) -> (score: f32) {
    for piece in board.pieces do if piece.color == color do score += piece_value(piece.type)
    return
}

num_pieces :: proc(board: chess.Board, match: proc(piece: chess.Piece) -> bool) -> (matches: int) {
    for piece in board.pieces do if match(piece) do matches += 1
    return
}

num_color :: #force_inline proc(board: chess.Board, color: chess.Color) -> int {
    if color == .White do return num_pieces(board, proc(p: chess.Piece) -> bool {return p.type != .None && p.color == .White})
    return num_pieces(board, proc(p: chess.Piece) -> bool {return p.type != .None && p.color == .Black})
}
