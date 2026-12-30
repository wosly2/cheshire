package chess

import sa "core:container/small_array"
import "core:slice"

Piece :: bit_field u8 {
    type:  PieceType | 3,
    color: Color     | 1,
}

Coord :: distinct u8

// checks if the coordinate is possible and returns a Coord u8
coord :: #force_inline proc "contextless" (file, rank: int) -> (Coord, bool) {
    if file < 0 || 7 < file || rank < 0 || 7 < rank {
        return 0, false
    } else {
        return Coord(rank * 8 + file), true
    }
}

file_rank :: proc(crd: Coord) -> (int, int) {
    return int(crd % 8), int(crd / 8)
}

Move :: struct {
    from:    Coord,
    to:      Coord,
    promote: Maybe(PieceType),
}

NO_MOVE :: Move{}

Board :: struct {
    pieces:     [64]Piece,
    en_passant: Maybe(Coord),
    halfmoves:  u16,
    fullmoves:  u16,
    flags:      bit_set[BoardFlag],
}

BoardFlag :: enum {
    BlackToMove, // White-to-move is assumed otherwise
    WhiteKingsideCastle,
    WhiteQueensideCastle,
    BlackKingsideCastle,
    BlackQueensideCastle,
}

PieceType :: enum u8 {
    None,
    King,
    Queen,
    Rook,
    Bishop,
    Knight,
    Pawn,
}

Color :: enum u8 {
    Black,
    White,
}

color_to_move :: proc(board: Board) -> Color {
    return .Black if .BlackToMove in board.flags else .White
}

opposite :: #force_inline proc(color: Color) -> Color {
    return .Black if color == .White else .White
}

pw :: #force_inline proc(t: PieceType) -> Piece {return Piece{type = t, color = .White}}
pb :: #force_inline proc(t: PieceType) -> Piece {return Piece{type = t, color = .Black}}
p :: #force_inline proc(c: Color) -> Piece {return Piece{type = .Pawn, color = c}}
rf :: #force_inline proc(file, rank: uint) -> Coord {return Coord(rank * 8 + file)}

BitBoard :: distinct u64

set_bit :: proc(board: ^BitBoard, idx: uint, value: bool) {
    if idx >= 64 {panic("BitBoard indexed past 63")}
    if value {board^ |= 1 << idx} else {board^ &= ~(1 << idx)}
}

get_bit :: proc(board: BitBoard, idx: uint) -> bool {
    if idx >= 64 {panic("BitBoard indexed past 63")}
    return (board >> idx) & 1 == 1
}

cond_bitboard :: proc(board: Board, cond: proc(_: Piece) -> bool) -> (bboard: BitBoard) {
    for i in 0 ..< 64 {
        p := board.pieces[i]
        if cond(p) {set_bit(&bboard, uint(i), true)}
    }
    return
}

// Rank range constants

RANK_0_LO, RANK_0_HI :: 0 * 8, 0 * 8 + 7
RANK_1_LO, RANK_1_HI :: 1 * 8, 1 * 8 + 7
RANK_2_LO, RANK_2_HI :: 2 * 8, 2 * 8 + 7
RANK_3_LO, RANK_3_HI :: 3 * 8, 3 * 8 + 7
RANK_4_LO, RANK_4_HI :: 4 * 8, 4 * 8 + 7
RANK_5_LO, RANK_5_HI :: 5 * 8, 5 * 8 + 7
RANK_6_LO, RANK_6_HI :: 6 * 8, 6 * 8 + 7
RANK_7_LO, RANK_7_HI :: 7 * 8, 7 * 8 + 7

// Move translation constants

RANK_UP_FILE_DOWN :: 7
RANK_UP :: 8
RANK_UP_FILE_UP :: 9
FILE_DOWN :: -1
FILE_UP :: 1
RANK_DOWN_FILE_DOWN :: -9
RANK_DOWN :: -8
RANK_DOWN_FILE_UP :: -7

// This can produce invalid coordinates, so ensure you're using a proper offset
add :: #force_inline proc(crd: Coord, x: int) -> Coord {
    return Coord(int(crd) + x)
}

make_unchecked_copy :: proc(board: Board, move: Move) -> Board {
    trial := board
    make_unchecked(&trial, move)
    return trial
}

make_unchecked :: proc(board: ^Board, move: Move) {
    piece_moved, piece_taken := board.pieces[move.from], board.pieces[move.to]

    // -- make our move! --

    // note that we don't
    // care if the move is
    // _technically_ illegal
    // for this position.

    // dont forget en passant, but if it doesn't exist make sure it's not where we're going :|
    en_passant_value := board.en_passant.(Coord) or_else move.to + 1

    // if castling
    castling := is_castling(board^, move)
    if castling != .None {
        rook: Coord
        side: int

        #partial switch castling {
        case .WhiteQueenside: rook, side = 0, 1
        case .WhiteKingside: rook, side = 7, -1
        case .BlackQueenside: rook, side = 56, 1
        case .BlackKingside: rook, side = 63, -1
        }

        board.pieces[rook] = {}
        board.pieces[move.from] = {}
        board.pieces[move.to] = piece_moved
        board.pieces[Coord(int(move.to) + side)] = Piece {
            type  = .Rook,
            color = (.White if piece_moved.color == .White else .Black),
        }

        // if en-passanting
    } else if piece_moved.color == (.Black if BoardFlag.BlackToMove in board.flags else .White) &&
       piece_moved.type == .Pawn &&
       board.en_passant != nil &&
       move.to == en_passant_value {
        board.pieces[move.to] = piece_moved
        board.pieces[move.from] = {}
        board.pieces[Coord(int(en_passant_value) + (RANK_DOWN if piece_moved.color == .White else RANK_UP))] = {}

        // otherwise
    } else {
        piece_to_place := piece_moved
        if promote_type, ok := move.promote.?; ok do piece_to_place = Piece {
            type  = promote_type,
            color = piece_moved.color,
        }

        board.pieces[move.to] = piece_to_place
        board.pieces[move.from] = {}
    }

    // -- move done! --

    // update move counts

    board.halfmoves += 1
    if piece_moved.type == .Pawn || piece_taken.type != .None {board.halfmoves = 0}

    if BoardFlag.BlackToMove in board.flags {
        board.flags -= {.BlackToMove}

        board.fullmoves += 1
    } else {
        board.flags += {.BlackToMove}
    }

    // determine castling status
    if piece_moved.type == .King {
        board.flags -=
            ({.WhiteQueensideCastle, .WhiteKingsideCastle} if piece_moved.color == .White else {.BlackQueensideCastle, .BlackKingsideCastle})
    }

    if move.to == 56 || move.from == 56 {board.flags -= {.BlackQueensideCastle}}
    if move.to == 63 || move.from == 63 {board.flags -= {.BlackKingsideCastle}}
    if move.to == 0 || move.from == 0 {board.flags -= {.WhiteQueensideCastle}}
    if move.to == 7 || move.from == 7 {board.flags -= {.WhiteKingsideCastle}}

    // recalc en passant
    board.en_passant = nil
    if piece_moved.type == .Pawn {
        diff := int(move.to) - int(move.from)
        if diff == 2 * RANK_UP || diff == 2 * RANK_DOWN {
            board.en_passant = Coord(int(move.from) + diff / 2)
        }
    }
}

make_checked :: proc(board: ^Board, move: Move) -> bool {
    moves := gen_moves(board^, move.from)[:]

    if slice.contains(moves, move) {
        make_unchecked(board, move)
        return true
    }

    free_all(context.temp_allocator)

    return false
}

/* === Domake & Unmake === */

Undo :: struct {
    move:        Move,
    piece_moved: Piece,
    piece_taken: Piece,
    en_passant:  Maybe(Coord),
    flags:       bit_set[BoardFlag],
}

Undoable_Board :: struct {
    inner: Board,
    // This uses a `Small_Array` as it is just a
    // `[1024]Undo` with a counter and better API.
    undos: sa.Small_Array(1024, Undo),
}

domake :: proc(board: ^Undoable_Board, move: Move) {
    sa.append(
        &board.undos,
        // the move, the piece moved, the piece taken, the en_passant state, the board flags
        Undo{move, board.inner.pieces[move.from], board.inner.pieces[move.to], board.inner.en_passant, board.inner.flags},
    )
    make_unchecked(&board.inner, move)
}

// Castling constants

BLACK_QUEENSIDE_CASTLE :: Move{60, 58, {}}
BLACK_KINGSIDE_CASTLE :: Move{60, 62, {}}
WHITE_QUEENSIDE_CASTLE :: Move{4, 2, {}}
WHITE_KINGSIDE_CASTLE :: Move{4, 6, {}}

BLACK_QUEENSIDE_ROOK :: Coord(56)
BLACK_KINGSIDE_ROOK :: Coord(63)
WHITE_QUEENSIDE_ROOK :: Coord(0)
WHITE_KINGSIDE_ROOK :: Coord(7)

BLACK_QUEENSIDE_ROOK_CASTLED :: Coord(59)
BLACK_KINGSIDE_ROOK_CASTLED :: Coord(61)
WHITE_QUEENSIDE_ROOK_CASTLED :: Coord(3)
WHITE_KINGSIDE_ROOK_CASTLED :: Coord(5)

unmake :: proc(board: ^Undoable_Board) {
    undo := sa.pop_back_safe(&board.undos) or_else panic("Cannot undo a board at its starting position!")

    // put back the moved and taken pieces
    board.inner.pieces[undo.move.from] = undo.piece_moved
    board.inner.pieces[undo.move.to] = undo.piece_taken

    // put back the board state
    board.inner.en_passant = undo.en_passant
    board.inner.flags = undo.flags

    color := undo.piece_moved.color

    // move the rook back if this was a castle
    if undo.piece_moved.type == .King {
        switch undo.move {
        case BLACK_QUEENSIDE_CASTLE: uncastle_rook(board, BLACK_QUEENSIDE_ROOK, BLACK_QUEENSIDE_ROOK_CASTLED, color)
        case BLACK_KINGSIDE_CASTLE: uncastle_rook(board, BLACK_KINGSIDE_ROOK, BLACK_KINGSIDE_ROOK_CASTLED, color)
        case WHITE_QUEENSIDE_CASTLE: uncastle_rook(board, WHITE_QUEENSIDE_ROOK, WHITE_QUEENSIDE_ROOK_CASTLED, color)
        case WHITE_KINGSIDE_CASTLE: uncastle_rook(board, WHITE_KINGSIDE_ROOK, WHITE_KINGSIDE_ROOK_CASTLED, color)
        }
    }

    // give back the pawn captured en passant
    if en_passant, ok := undo.en_passant.?; ok && undo.piece_moved.type == .Pawn && undo.move.to == en_passant {
        ep_pawn_square: Coord
        switch color {
        case .Black: ep_pawn_square = add(en_passant, RANK_UP)
        case .White: ep_pawn_square = add(en_passant, RANK_DOWN)
        }

        board.inner.pieces[ep_pawn_square] = Piece {
            type  = .Pawn,
            color = opposite(color),
        }
    }
}

uncastle_rook :: proc(board: ^Undoable_Board, start, castled: Coord, color: type_of(Piece{}.color)) {
    board.inner.pieces[start] = Piece {
        type  = .Rook,
        color = color,
    }
    board.inner.pieces[castled] = Piece {
        type = .None,
    }
}
