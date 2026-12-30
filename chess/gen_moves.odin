package chess

// does not care about board color-to-move, only cares about possible moves for the piece chosen
gen_pseudo_moves :: proc(board: Board, crd: Coord) -> (moves: [dynamic]Move) {
    piece := board.pieces[crd]

    switch piece.type {
    case .None: return {}
    case .King: moves = king_pseudo_moves(board, crd, piece.color)
    case .Queen: moves = slide_pseudo_moves(board, crd, true, true)
    case .Rook: moves = slide_pseudo_moves(board, crd, false, true)
    case .Bishop: moves = slide_pseudo_moves(board, crd, true, false)
    case .Knight: moves = move_offset_pseudo_moves(crd, KNT_OFFS)
    case .Pawn: moves = pawn_pseudo_moves(board, crd, piece.color)
    }

    return moves
}


// does not care about board color-to-move, only cares about possible moves for the piece chosen.
// this function relies on `gen_pseudo_moves`.
gen_moves :: proc(board: Board, crd: Coord) -> (moves: [dynamic]Move) {
    moves = gen_pseudo_moves(board, crd)
    piece := board.pieces[crd]

    if piece.type == .None do return

    temp_moves := moves[:]; moves = {}
    for move in temp_moves {
        taken := board.pieces[move.to]

        if taken.type != .None && taken.color == piece.color do continue

        moved_board := board
        make_unchecked(&moved_board, move)
        if king_is_in_check(moved_board, piece.color) do continue

        castle_unsafe := false
        if is_castling(board, move) != .None {
            enemy: Color = .Black if piece.color == .White else .White
            through := Coord((int(move.from) + int(move.to)) / 2) // f-file / d-file square
            castle_unsafe = square_is_attacked(board, move.from, enemy) || square_is_attacked(board, through, enemy)
        }

        if castle_unsafe do continue

        append(&moves, move)
    }

    return moves
}

// this function relies on `gen_moves`
all_moves :: proc(board: Board, color: Color) -> [dynamic]Move {
    candidates := make([dynamic]Move, context.temp_allocator)
    for i in 0 ..< 64 {
        piece := board.pieces[i]
        if piece.type != .None && piece.color == color {
            append(&candidates, ..gen_moves(board, Coord(i))[:])
        }
    }

    return candidates
}

KNG_OFFS := [][2]int{{-1, 1}, {0, 1}, {1, 1}, {-1, 0}, {1, 0}, {-1, -1}, {0, -1}, {1, -1}}
KNT_OFFS := [][2]int{{2, 1}, {2, -1}, {-2, 1}, {-2, -1}, {1, 2}, {1, -2}, {-1, 2}, {-1, -2}}
W_PWN_OFFS := [][2]int{{0, 1}}
B_PWN_OFFS := [][2]int{{0, -1}}
W_PWN_ATK_OFFS := [][2]int{{-1, 1}, {1, 1}}
B_PWN_ATK_OFFS := [][2]int{{-1, -1}, {1, -1}}

append_pawn_move :: proc(moves: ^[dynamic]Move, from, to: Coord, color: Color) {
    reaches_last_rank := (int(to) >= 56) if color == .White else (int(to) <= 7)

    if reaches_last_rank {
        for t in ([4]PieceType{.Queen, .Rook, .Bishop, .Knight}) {
            append(moves, Move{from = from, to = to, promote = t})
        }
    } else {
        append(moves, Move{from = from, to = to})
    }
}

// does not check for illegal captures
pawn_pseudo_moves :: proc(board: Board, crd: Coord, color: Color) -> (moves: [dynamic]Move) {
    // forward moves (single move, and double from the start rank)
    pushes := move_offset_pseudo_moves(crd, W_PWN_OFFS if color == .White else B_PWN_OFFS)
    defer delete(pushes)

    // double jumping

    start_rank_l := Coord(RANK_1_LO if color == .White else RANK_6_LO)
    start_rank_h := Coord(RANK_1_HI if color == .White else RANK_6_HI)
    if start_rank_l <= crd && crd <= start_rank_h {
        jumps_over := Coord(int(crd) + (RANK_UP if color == .White else RANK_DOWN))
        if board.pieces[jumps_over].type == .None {
            to := Coord(int(crd) + (2 * RANK_UP if color == .White else 2 * RANK_DOWN))
            append(&pushes, Move{from = crd, to = to})
        }
    }

    // no forward taking :/
    for move in pushes {
        if board.pieces[move.to].type == .None {
            append_pawn_move(&moves, crd, move.to, color)
        }
    }

    // attacking moves
    for move in move_offset_pseudo_moves(crd, W_PWN_ATK_OFFS if color == .White else B_PWN_ATK_OFFS) {
        // don't forget the siren that is the en passant :3
        is_en_passant: bool
        #partial switch en_passant in board.en_passant {
        case Coord: is_en_passant = move.to == en_passant
        }

        // don't check color here because WE DON'T CHECK ILLEGAL CAPTURES HERE
        if board.pieces[move.to].type != .None || is_en_passant {
            append_pawn_move(&moves, crd, move.to, color)
        }
    }

    return moves
}

king_pseudo_moves :: proc(board: Board, crd: Coord, color: Color) -> [dynamic]Move {
    moves := move_offset_pseudo_moves(crd, KNG_OFFS)

    // castling! we just have to move the king to the proper spot, and the make proc will castle itself
    switch color {
    case .White:
        if BoardFlag.WhiteKingsideCastle in board.flags {
            if board.pieces[5].type == .None && board.pieces[6].type == .None {
                append(&moves, Move{from = crd, to = 6})
            }
        }
        if BoardFlag.WhiteQueensideCastle in board.flags {
            if board.pieces[1].type == .None && board.pieces[2].type == .None && board.pieces[3].type == .None {
                append(&moves, Move{from = crd, to = 2})
            }
        }
    case .Black:
        if BoardFlag.BlackKingsideCastle in board.flags {
            if board.pieces[61].type == .None && board.pieces[62].type == .None {
                append(&moves, Move{from = crd, to = 62})
            }
        }
        if BoardFlag.BlackQueensideCastle in board.flags {
            if board.pieces[57].type == .None && board.pieces[58].type == .None && board.pieces[59].type == .None {
                append(&moves, Move{from = crd, to = 58})
            }
        }
    }

    return moves
}

// does not check for illegal captures
move_offset_pseudo_moves :: proc(crd: Coord, offs: [][2]int) -> [dynamic]Move {
    moves := make([dynamic]Move, context.temp_allocator)

    fr := [2]int{int(crd % 8), int(crd / 8)}

    for off in offs {
        fr_off := fr + off
        to := coord(fr_off.x, fr_off.y) or_continue
        append(&moves, Move{from = crd, to = to})
    }

    return moves
}

Slide :: struct {
    n:   int,
    inc: int,
}

slide_ray :: proc(moves: ^[dynamic]Move, board: Board, crd: Coord, slides: []Slide) {
    for slide in slides {
        for i in 1 ..= slide.n {
            to := Coord(int(crd) + slide.inc * i)
            append(moves, Move{from = crd, to = to})
            if board.pieces[to].type != .None {
                break
            }
        }
    }
}

// does not check for illegal captures
slide_pseudo_moves :: proc(board: Board, crd: Coord, diag: bool, card: bool) -> [dynamic]Move {
    moves := make([dynamic]Move, allocator = context.temp_allocator)

    file, rank := int(crd % 8), int(crd / 8)

    slides := [8]Slide {
        Slide{n = min(7 - file, 7 - rank), inc = RANK_UP_FILE_UP},
        Slide{n = min(file, 7 - rank), inc = RANK_UP_FILE_DOWN},
        Slide{n = min(7 - file, rank), inc = RANK_DOWN_FILE_UP},
        Slide{n = min(file, rank), inc = RANK_DOWN_FILE_DOWN},
        Slide{n = 7 - rank, inc = RANK_UP},
        Slide{n = rank, inc = RANK_DOWN},
        Slide{n = 7 - file, inc = FILE_UP},
        Slide{n = file, inc = FILE_DOWN},
    }

    if diag {slide_ray(&moves, board, crd, slides[0:4])}
    if card {slide_ray(&moves, board, crd, slides[4:8])}

    return moves
}
