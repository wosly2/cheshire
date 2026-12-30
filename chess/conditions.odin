package chess

square_is_attacked :: proc(board: Board, crd: Coord, attacked_by: Color) -> bool {
    fake_board := board

    attack_pieces := []PieceType{.Bishop, .Rook, .Knight, .King}

    for piece in attack_pieces {
        fake_board.pieces[crd] = Piece {
            type  = piece,
            color = opposite(attacked_by),
        }

        // king works here because pseudo moves can put it in check
        attack_moves := gen_pseudo_moves(fake_board, crd)

        for move in attack_moves {
            attacker := Piece {
                type  = piece,
                color = attacked_by,
            }

            move_to := board.pieces[move.to]

            if move_to == attacker ||
               (move_to == Piece{type = .Queen, color = attacked_by} && (piece == .Rook || piece == .Bishop)) {
                return true
            }
        }
    }

    // paaawnn cheeeckkkk

    pawn_rank_offset := -1 if attacked_by == .White else 1
    file, rank := file_rank(crd)
    pawn_locs := [2][2]int{{file - 1, rank + pawn_rank_offset}, {file + 1, rank + pawn_rank_offset}}

    pawn := Piece {
        type  = .Pawn,
        color = attacked_by,
    }

    for pawn_loc in pawn_locs {
        pawn_crd := coord(pawn_loc.x, pawn_loc.y) or_continue

        if board.pieces[pawn_crd] == pawn {
            return true
        }
    }

    return false
}

Castles :: enum {
    None,
    WhiteQueenside,
    WhiteKingside,
    BlackQueenside,
    BlackKingside,
}

is_castling :: proc(board: Board, move: Move) -> Castles {
    piece_moved := board.pieces[move.from]
    if piece_moved == pw(.King) && move.from == 4 && move.to == 2 {return .WhiteQueenside}
    if piece_moved == pw(.King) && move.from == 4 && move.to == 6 {return .WhiteKingside}
    if piece_moved == pb(.King) && move.from == 60 && move.to == 58 {return .BlackQueenside}
    if piece_moved == pb(.King) && move.from == 60 && move.to == 62 {return .BlackKingside}
    return .None
}

pawn_is_promoted :: proc(board: Board, move: Move) -> bool {
    piece := board.pieces[move.from]
    if piece.type != .Pawn {return false}
    promote_rank_l := Coord(RANK_7_LO if piece.color == .White else RANK_0_LO)
    promote_rank_h := Coord(RANK_7_HI if piece.color == .White else RANK_0_HI)
    return promote_rank_l <= move.to && move.to <= promote_rank_h
}

takes_own_color :: proc(board: Board, move: Move) -> bool {
    taken := board.pieces[move.to]
    return taken.type != .None && taken.color == board.pieces[move.from].color
}

king_is_in_check :: proc(board: Board, king_color: Color) -> bool {
    // find king
    king_coord: Coord
    for piece, i in board.pieces {
        if piece.type == .King && piece.color == king_color {
            king_coord = Coord(i)
        }
    }

    return square_is_attacked(board, king_coord, opposite(king_color))
}
